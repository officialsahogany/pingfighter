extends RefCounted

const PULSE_MSEC := 250
const PULSE_BRIGHTNESS := 0.60
const ESCAPE_HITS := 20
const ESCAPE_Y := 1.5
const PAYLOAD_DEBOUNCE_MSEC := 500
var last_payload_msec: Dictionary = {}
var last_payload: Dictionary = {}
var last_hit_msec: Dictionary = {}
var consecutive_hits := 0
var escape_count := 0
var paddle_hits: Dictionary = {}
# 피드백28 B5: 활주 접촉의 구슬 찌그러짐(탱탱볼) 요청. serial 은 연출 소유자(hud_orb_dent_presentation)가 소비한다.
var paddle_wobble: Dictionary = {}
var _paddle_wobble_serial := 0
# 활주 반동 발사(사용자 결정 2026-09-22): 플레이어 활주가 구슬에 닿은 접촉 프레임의 요청. serial 은 공 경로
# (hud_bumper_dwell_state.consume_paddle_dash_recoil)가 소비한다. 걷기 접촉은 요청을 내지 않는다.
var paddle_dash_recoil: Dictionary = {}
var _paddle_dash_recoil_serial := 0


func register_paddle_wobble(obstacle_id: String, bounce_dir: int, now_msec: int, bounce_scale: float = 1.0) -> void:
	_paddle_wobble_serial += 1
	paddle_wobble = {"serial": _paddle_wobble_serial, "obstacle_id": obstacle_id, "bounce_dir": bounce_dir, "now": now_msec, "bounce_scale": maxf(0.0, bounce_scale)}


func has_pending_paddle_wobble(consumed_serial: int) -> bool:
	return not paddle_wobble.is_empty() and int(paddle_wobble.get("serial", 0)) > consumed_serial


func register_paddle_hit(obstacle_id: String, kind: String, from_side: int, now_msec: int) -> void:
	last_hit_msec[obstacle_id] = now_msec
	paddle_hits[obstacle_id] = {"kind": kind, "from_side": from_side, "now": now_msec, "strength": 1.0 if kind == "dash" else 0.4}
	if kind == "dash":
		_paddle_dash_recoil_serial += 1
		paddle_dash_recoil = {"serial": _paddle_dash_recoil_serial, "obstacle_id": obstacle_id, "from_side": from_side, "now": now_msec}


func has_pending_paddle_dash_recoil(consumed_serial: int) -> bool:
	return not paddle_dash_recoil.is_empty() and int(paddle_dash_recoil.get("serial", 0)) > consumed_serial

func get_paddle_hit(obstacle_id: String) -> Dictionary:
	var hit: Dictionary = paddle_hits.get(obstacle_id, {})
	if hit.is_empty() or int(last_hit_msec.get(obstacle_id, -1)) != int(hit.now):
		return {}
	return hit

func paddle_brightness(obstacle_id: String, now_msec: int) -> float:
	var hit := get_paddle_hit(obstacle_id)
	if hit.is_empty():
		return 0.0
	var elapsed := now_msec - int(hit.now)
	return float(hit.strength) * (1.0 - float(elapsed) / PULSE_MSEC) if elapsed >= 0 and elapsed < PULSE_MSEC else 0.0

func register_hit(obstacle_id: String, now_msec: int) -> void:
	last_hit_msec[obstacle_id] = now_msec
	consecutive_hits += 1

# 월영참/혈영참 관통(2026-09-20): 관통 접촉은 테두리 펄스(brightness)만 남기고 군집 탈출 스트릭·페이로드 디바운스는 건드리지 않는다.
func register_pierce(obstacle_id: String, now_msec: int) -> void:
	last_hit_msec[obstacle_id] = now_msec

func can_apply_payload(obstacle_id: String, now_msec: int) -> bool:
	return now_msec - int(last_payload_msec.get(obstacle_id, -PAYLOAD_DEBOUNCE_MSEC)) >= PAYLOAD_DEBOUNCE_MSEC

func record_payload(obstacle_id: String, now_msec: int, result: Dictionary) -> void:
	last_payload = result
	if not result.get("applied", []).is_empty():
		last_payload_msec[obstacle_id] = now_msec

func brightness(obstacle_id: String, now_msec: int) -> float:
	var elapsed := now_msec - int(last_hit_msec.get(obstacle_id, -PULSE_MSEC - 1))
	if elapsed < 0 or elapsed >= PULSE_MSEC:
		return 0.0
	return PULSE_BRIGHTNESS * (1.0 - float(elapsed) / PULSE_MSEC)

func apply_escape(velocity: Vector2, impact_y: float, height: float) -> Vector2:
	if consecutive_hits < ESCAPE_HITS:
		return velocity
	# Walls and empty flight steps keep the streak; a paddle/other obstacle ends it.
	# A9 deliberately adds energy only on the twentieth repeated bumper contact.
	var direction := signf(velocity.y) if absf(velocity.y) > 0.001 else (1.0 if impact_y < height * 0.5 else -1.0)
	velocity.y += direction * ESCAPE_Y
	consecutive_hits = 0
	escape_count += 1
	return velocity

func observe_event(event: String) -> void:
	if event in ["none", "wall", "hud_obstacle"]:
		return
	consecutive_hits = 0
	if event in ["player_scored", "boss_scored"]:
		reset()

func reset() -> void:
	last_hit_msec.clear()
	last_payload_msec.clear()
	last_payload.clear()
	consecutive_hits = 0
	# 피드백28 B5(코덱스 리뷰 P2-2): 끝난 찌그러짐 요청은 서브/리셋에서 지운다. serial 은 단조(되감지 않음)라
	# 연출 소유자의 소비 번호와 어긋나 옛 요청이 되살아나지 않는다.
	paddle_wobble = {}
	paddle_dash_recoil = {}

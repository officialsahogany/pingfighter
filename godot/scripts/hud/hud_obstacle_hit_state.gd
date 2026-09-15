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

func register_hit(obstacle_id: String, now_msec: int) -> void:
	last_hit_msec[obstacle_id] = now_msec
	consecutive_hits += 1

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

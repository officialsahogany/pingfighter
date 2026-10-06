extends RefCounted

const Trigger := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const BombState := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const ShortHitstopState := preload("res://scripts/core/short_hitstop_state.gd")
const SKILL_ID := "sanjeok_club_strike"
const COOLDOWN_FRAMES := 30.0 * 60.0
const PREPARE_LEAD_FRAMES := 30.0
# 사용자 2026-09-27: 기를 모으는 시간은 잡을 때마다 무작위로 새로 정하고, 산적 발밑 게이지로 보여 준다.
# 사용자 2026-10-06: 그 범위를 1~3초에서 0.7~2초로 줄였다.
const CHARGE_MIN_FRAMES := 42.0
const CHARGE_MAX_FRAMES := 120.0
# 응축의 마지막 0.1초는 방망이를 뒤로 젖히는 스윙 자세(공격 시트 2번)와 휘두르는 소리다.
const SWING_LEAD_FRAMES := 6.0
const RECOVERY_FRAMES := 30.0
# 맞히는 순간의 타격감: 세계 정지(선풍각 6프레임보다 무겁게), 세로가 강한 감쇠 흔들림, 게이지가 터지며 사라지는 시간.
const IMPACT_HITSTOP_FRAMES := 8.0
const IMPACT_SHAKE_SECONDS := 0.34
const IMPACT_SHAKE_PEAK := Vector2(6.0, 11.0)
const GAUGE_BURST_FRAMES := 14.0
const SPEED_MULTIPLIER := 1.5
const DEFENSIVE_RETURNS := ["holy_barrier", "horn_strawberry_field", "lingpet_bone_barrier", "adversity_armor", "brick_wall", "trampoline", "campfire"]

var cooldown_remaining_frames := COOLDOWN_FRAMES
var preparing := false
var prepare_frame := 0
var recovery_remaining_frames := 0.0
var restore_speed := 0.0
var boosted_speed := 0.0
var flash_frames := 0.0
var cooldown_paused := false
var charge_remaining_frames := 0.0
var charge_total_frames := 0.0
var swing_cue_played := false
var gauge_burst_active := false
var held_ball_pos := Vector2.ZERO
var held_boss_pos := Vector2.ZERO
var pending_restore_speed := 0.0
var normal_return_speed := 0.0
# The impact event is presentation only. The serial never rewinds, so a
# detached host can adopt it once and react to every later change.
var impact_serial := 0
var impact_position := Vector2.ZERO
var impact_velocity := Vector2.ZERO
var impact_usec := 0
var bomb_state := BombState.new()
# The charge roll runs inside the paddle-bounce path. Its own generator keeps
# the global RNG sequence identical to an ordinary boss return.
var _charge_rng := RandomNumberGenerator.new()


func _init() -> void:
	_charge_rng.randomize()


func seed_charge_rng(value: int) -> void:
	_charge_rng.seed = value


func roll_charge_frames() -> float:
	return _charge_rng.randf_range(CHARGE_MIN_FRAMES, CHARGE_MAX_FRAMES)


func reset_slot_cooldown(skill_id: String) -> bool:
	if skill_id != SKILL_ID:
		return false
	cooldown_remaining_frames = 0.0
	flash_frames = 30.0
	return true


func reset() -> void:
	cooldown_remaining_frames = COOLDOWN_FRAMES
	bomb_state.reset()
	reset_round()


func reset_round() -> void:
	bomb_state.reset_round()
	preparing = false
	prepare_frame = 0
	recovery_remaining_frames = 0.0
	restore_speed = 0.0
	boosted_speed = 0.0
	flash_frames = 0.0
	cooldown_paused = false
	charge_remaining_frames = 0.0
	charge_total_frames = 0.0
	swing_cue_played = false
	gauge_burst_active = false
	held_ball_pos = Vector2.ZERO
	held_boss_pos = Vector2.ZERO
	pending_restore_speed = 0.0
	normal_return_speed = 0.0


func update(fps_scale: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	_update_club(fps_scale, context)
	bomb_state.update(fps_scale, context, deps, preparing or is_holding_ball() or recovery_remaining_frames > 0.0)
	return {}


func _update_club(fps_scale: float, context: Dictionary) -> Dictionary:
	if int(context.get("current_stage", 1)) != 1:
		reset()
		return {}
	var step := maxf(0.0, fps_scale)
	flash_frames = maxf(0.0, flash_frames - step)
	if not bool(context.get("ball_active", false)):
		reset_round()
		return {}
	recovery_remaining_frames = maxf(0.0, recovery_remaining_frames - step)
	cooldown_paused = bool(context.get("active_item_boss_skill_cooldown_paused", false))
	if not cooldown_paused:
		cooldown_remaining_frames = maxf(0.0, cooldown_remaining_frames - step)
	preparing = false
	if is_holding_ball() or cooldown_remaining_frames > 0.0 or _blocked(context) or recovery_remaining_frames > 0.0:
		return {}
	var velocity: Vector2 = context.get("ball_vel", Vector2.ZERO)
	var position: Vector2 = context.get("ball_pos", Vector2.ZERO)
	var boss_position: Vector2 = context.get("boss_pos", Vector2(0, 25))
	var contact_y := boss_position.y + float(context.get("boss_hitbox_height", 20.0)) + float(context.get("ball_size", 10.0))
	var approach_speed := -velocity.y * maxf(0.01, float(context.get("ball_impact_boost", 1.0)))
	if approach_speed <= 0.01 or position.y < contact_y:
		return {}
	var arrival_frames := (position.y - contact_y) / approach_speed
	preparing = arrival_frames <= PREPARE_LEAD_FRAMES
	# The actual downswing belongs to release, after the rolled contact hold.
	prepare_frame = 0
	return {}


func register_boss_hit(velocity: Vector2, context: Dictionary, deps: Dictionary = {}, incoming_effective_speed: float = 0.0, ordinary_return_speed: float = 0.0) -> Vector2:
	if is_holding_ball() or cooldown_remaining_frames > 0.0 or _blocked(context) or velocity.length() <= 0.01:
		return velocity
	cooldown_remaining_frames = COOLDOWN_FRAMES
	preparing = false
	flash_frames = 30.0
	if Parry.try_parry(SKILL_ID, "방망이강타", context, deps):
		return velocity
	pending_restore_speed = incoming_effective_speed if incoming_effective_speed > 0.0 else velocity.length()
	normal_return_speed = ordinary_return_speed if ordinary_return_speed > 0.0 else velocity.length()
	held_ball_pos = context.get("ball_pos", Vector2.ZERO)
	held_boss_pos = context.get("boss_pos", Vector2.ZERO)
	charge_total_frames = roll_charge_frames()
	charge_remaining_frames = charge_total_frames
	swing_cue_played = false
	gauge_burst_active = false
	return Vector2.ZERO


func is_holding_ball() -> bool:
	return charge_remaining_frames > 0.0


func capture_bounced_ball(position: Vector2) -> void:
	if is_holding_ball():
		# Use the collision owner's corrected contact, never its pre-step position.
		held_ball_pos = position


func pin_held_ball(scene: Dictionary) -> void:
	if not is_holding_ball():
		return
	scene["ball_pos"] = held_ball_pos
	scene["ball_vel"] = Vector2.ZERO
	scene["ball_spin_strength"] = 0.0
	scene["ball_impact_boost"] = 1.0
	scene["ball_boost_decay_rate"] = 1.0
	scene["ball_min_boost"] = 1.0


# Only BallUpdate advances this clock, after global freeze guards. Effects/AI
# may still tick while the ball is paused and must never consume charge time.
func advance_ball_hold(fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary = {}) -> bool:
	if not is_holding_ball():
		return false
	pin_held_ball(scene)
	var interrupted := _blocked(context)
	charge_remaining_frames = maxf(0.0, charge_remaining_frames - maxf(0.0, fps_scale))
	if not interrupted and charge_remaining_frames > 0.0001:
		if not swing_cue_played and charge_remaining_frames <= SWING_LEAD_FRAMES:
			swing_cue_played = true
			_play_audio(deps, "play_sanjeok_club_swing")
		return true
	charge_remaining_frames = 0.0
	if interrupted:
		# Cancellation returns a normal ball instead of leaving a zero-speed ball.
		scene["ball_vel"] = Vector2(0.0, pending_restore_speed)
		normal_return_speed = 0.0
	else:
		restore_speed = pending_restore_speed
		boosted_speed = normal_return_speed * SPEED_MULTIPLIER
		scene["ball_vel"] = Vector2(0.0, boosted_speed)
		recovery_remaining_frames = RECOVERY_FRAMES
		flash_frames = 30.0
		_publish_impact(scene["ball_vel"], deps)
	pending_restore_speed = 0.0
	return true


# The release tick is the contact: freeze the world, shake it, crack the bat
# and pulse the ball. The ball stays on the contact point through the freeze
# because this tick never reaches step_motion.
func _publish_impact(velocity: Vector2, deps: Dictionary) -> void:
	impact_serial += 1
	impact_position = held_ball_pos
	impact_velocity = velocity
	impact_usec = Time.get_ticks_usec()
	gauge_burst_active = true
	var hitstop: Object = ShortHitstopState.from_round(deps.get("round_state", null))
	if hitstop != null:
		hitstop.request_frames(IMPACT_HITSTOP_FRAMES)
	var feedback: Object = deps.get("feedback", null)
	if feedback != null and feedback.has_method("max_decaying_screen_shake"):
		feedback.max_decaying_screen_shake(IMPACT_SHAKE_SECONDS, IMPACT_SHAKE_PEAK.x, IMPACT_SHAKE_PEAK.y)
	_play_audio(deps, "play_sanjeok_club_crack")
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(held_ball_pos, velocity, 1.0, SKILL_ID)


func _play_audio(deps: Dictionary, method: String) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method(method):
		audio.call(method)


func get_charge_progress() -> float:
	if not is_holding_ball():
		return 0.0
	return clampf(1.0 - charge_remaining_frames / maxf(1.0, charge_total_frames), 0.0, 1.0)


func is_swinging() -> bool:
	return is_holding_ball() and charge_remaining_frames <= SWING_LEAD_FRAMES


# Presentation clocks for the battle sprite: 0..1 through the last SWING_LEAD_FRAMES of the charge
# (the club whips round), then 0..1 through the recovery after contact (-1 outside each).
func get_swing_progress() -> float:
	if not is_swinging():
		return -1.0
	return clampf(1.0 - charge_remaining_frames / SWING_LEAD_FRAMES, 0.0, 1.0)


func get_recovery_progress() -> float:
	if recovery_remaining_frames <= 0.0:
		return -1.0
	return clampf(1.0 - recovery_remaining_frames / RECOVERY_FRAMES, 0.0, 1.0)


# 0 at the contact tick, 1 when the burst has faded; -1 when no gauge remains.
# Recovery ticks on the effects path, so the burst holds its peak through the
# hitstop freeze and then fades.
func get_gauge_burst() -> float:
	if not gauge_burst_active or recovery_remaining_frames <= 0.0:
		return -1.0
	var elapsed := RECOVERY_FRAMES - recovery_remaining_frames
	if elapsed >= GAUGE_BURST_FRAMES:
		return -1.0
	return clampf(elapsed / GAUGE_BURST_FRAMES, 0.0, 1.0)


func get_ai_context() -> Dictionary:
	return {"sanjeok_club_holding": is_holding_ball(), "sanjeok_club_hold_boss_pos": held_boss_pos}


func register_player_hit(velocity: Vector2) -> Vector2:
	if restore_speed <= 0.0:
		return velocity
	var original := restore_speed
	restore_speed = 0.0
	boosted_speed = 0.0
	normal_return_speed = 0.0
	return velocity.normalized() * original if velocity.length_squared() > 0.0001 else Vector2(0, -original)


func get_ball_speed_cap() -> float:
	return boosted_speed


func restore_defensive_return(event: String, scene: Dictionary) -> void:
	if restore_speed <= 0.0 or event not in DEFENSIVE_RETURNS:
		return
	var velocity: Vector2 = scene.get("ball_vel", Vector2.ZERO)
	if velocity.y >= 0.0:
		return
	scene["ball_vel"] = register_player_hit(velocity)
	scene["ball_impact_boost"] = 1.0
	scene["ball_boost_decay_rate"] = 1.0
	scene["ball_min_boost"] = 1.0


func get_draw_context() -> Dictionary:
	var result := {
		"sanjeok_club_preparing": preparing, "sanjeok_club_boost_active": restore_speed > 0.0,
		"sanjeok_club_holding": is_holding_ball(), "sanjeok_club_hold_ball_pos": held_ball_pos,
		"sanjeok_club_charge_progress": get_charge_progress(),
		"sanjeok_club_charge_seconds": charge_total_frames / 60.0,
		"sanjeok_club_swinging": is_swinging(),
		"sanjeok_club_swing_progress": get_swing_progress(),
		"sanjeok_club_recovery_progress": get_recovery_progress(),
		"sanjeok_club_gauge_burst": get_gauge_burst(),
		"sanjeok_club_impact_serial": impact_serial,
		"sanjeok_club_impact_pos": impact_position,
		"sanjeok_club_impact_velocity": impact_velocity,
		"sanjeok_club_impact_usec": impact_usec,
	}
	result.merge(bomb_state.get_draw_context())
	if bomb_state.is_winding_up():
		# 피드백28 B7: 준비동작은 들어 올린 자세(0번 프레임)로 멈춰 있고, 던지는 24프레임이 1→3 을 잇는다.
		result["boss_dash_active"] = false
		result["boss_hit_active"] = true
		result["boss_hit_frame"] = 0
	elif bomb_state.throw_remaining_frames > 0.0:
		result["boss_dash_active"] = false
		result["boss_hit_active"] = true
		result["boss_hit_frame"] = mini(3, 1 + int((BombState.THROW_POSE_FRAMES - bomb_state.throw_remaining_frames) / 8.0))
	if preparing or is_holding_ball() or recovery_remaining_frames > 0.0:
		result["boss_dash_active"] = false
		result["boss_hit_active"] = true
		result["boss_hit_frame"] = prepare_frame if preparing else mini(7, 3 + int((RECOVERY_FRAMES - recovery_remaining_frames) / 6.0))
		if is_holding_ball():
			result["boss_hit_frame"] = 2 if is_swinging() else 1
	return result


func get_hud_context() -> Dictionary:
	var ready := cooldown_remaining_frames <= 0.0
	var status := "ready" if ready else "charging"
	if cooldown_paused and not ready: status = "paused"
	if preparing or is_holding_ball() or recovery_remaining_frames > 0.0: status = "casting"
	return {
		"sanjeok_boss_skill_hud_active": true,
		"sanjeok_boss_skill_hud_skills": [{
			"id": SKILL_ID, "label": "방망이강타", "name": "방망이강타",
			"trigger_type": Trigger.TRIGGER_ON_BOSS_HIT,
			"trigger_label": Trigger.get_label(Trigger.TRIGGER_ON_BOSS_HIT),
			"progress": 1.0 - cooldown_remaining_frames / COOLDOWN_FRAMES,
			"cooldown_remaining": cooldown_remaining_frames / 60.0,
			"cooldown_total": 30.0, "sort_remaining": cooldown_remaining_frames / 60.0,
			"cooldown_contract": "time", "initial_ready_allowed": false,
			"ready": ready, "used": false, "status": status,
			"flash": clampf(flash_frames / 30.0, 0.0, 1.0), "color": Color(0.74, 0.45, 0.18),
		}, bomb_state.get_hud_entry()],
	}


func _blocked(context: Dictionary) -> bool:
	return (
		bomb_state.throw_remaining_frames > 0.0
		or bomb_state.is_winding_up()
		or bool(context.get("active_item_boss_skill_cooldown_paused", false))
		or bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("boss_whip_post_stun_active", false))
		or bool(context.get("boss_defeat_active", false))
		or bool(context.get("boss_victory_active", false))
	)

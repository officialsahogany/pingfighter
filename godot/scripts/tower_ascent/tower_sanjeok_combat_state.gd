extends RefCounted

const Trigger := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const BombState := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const SKILL_ID := "sanjeok_club_strike"
const COOLDOWN_FRAMES := 30.0 * 60.0
const PREPARE_LEAD_FRAMES := 30.0
const CHARGE_FRAMES := 60.0
const RECOVERY_FRAMES := 30.0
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
var held_ball_pos := Vector2.ZERO
var held_boss_pos := Vector2.ZERO
var pending_restore_speed := 0.0
var normal_return_speed := 0.0
var bomb_state := BombState.new()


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
	# The actual downswing belongs to release, after the one-second contact hold.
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
	charge_remaining_frames = CHARGE_FRAMES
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
func advance_ball_hold(fps_scale: float, scene: Dictionary, context: Dictionary) -> bool:
	if not is_holding_ball():
		return false
	pin_held_ball(scene)
	var interrupted := _blocked(context)
	charge_remaining_frames = maxf(0.0, charge_remaining_frames - maxf(0.0, fps_scale))
	if not interrupted and charge_remaining_frames > 0.0001:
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
	pending_restore_speed = 0.0
	return true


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
		"sanjeok_club_charge_progress": 1.0 - charge_remaining_frames / CHARGE_FRAMES,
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
		result["boss_hit_frame"] = mini(3, 1 + int((24.0 - bomb_state.throw_remaining_frames) / 8.0))
	if preparing or is_holding_ball() or recovery_remaining_frames > 0.0:
		result["boss_dash_active"] = false
		result["boss_hit_active"] = true
		result["boss_hit_frame"] = prepare_frame if preparing else mini(7, 3 + int((RECOVERY_FRAMES - recovery_remaining_frames) / 6.0))
		if is_holding_ball():
			result["boss_hit_frame"] = 1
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

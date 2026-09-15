extends RefCounted

const Trigger := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const SKILL_ID := "sanjeok_club_strike"
const COOLDOWN_FRAMES := 30.0 * 60.0
const PREPARE_LEAD_FRAMES := 30.0
const SWING_LEAD_FRAMES := 8.0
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


func reset_slot_cooldown(skill_id: String) -> bool:
	if skill_id != SKILL_ID:
		return false
	cooldown_remaining_frames = 0.0
	flash_frames = 30.0
	return true


func reset() -> void:
	cooldown_remaining_frames = COOLDOWN_FRAMES
	reset_round()


func reset_round() -> void:
	preparing = false
	prepare_frame = 0
	recovery_remaining_frames = 0.0
	restore_speed = 0.0
	boosted_speed = 0.0
	flash_frames = 0.0
	cooldown_paused = false


func update(fps_scale: float, context: Dictionary, _deps: Dictionary = {}) -> Dictionary:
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
	if cooldown_remaining_frames > 0.0 or _blocked(context) or recovery_remaining_frames > 0.0:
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
	# Lift and hold the club early, start the downswing just before contact.
	prepare_frame = 2 if arrival_frames <= SWING_LEAD_FRAMES else 0
	return {}


func register_boss_hit(velocity: Vector2, context: Dictionary, deps: Dictionary = {}, incoming_effective_speed: float = 0.0) -> Vector2:
	if cooldown_remaining_frames > 0.0 or _blocked(context) or velocity.length() <= 0.01:
		return velocity
	cooldown_remaining_frames = COOLDOWN_FRAMES
	preparing = false
	flash_frames = 30.0
	if Parry.try_parry(SKILL_ID, "방망이강타", context, deps):
		return velocity
	restore_speed = incoming_effective_speed if incoming_effective_speed > 0.0 else velocity.length()
	boosted_speed = restore_speed * SPEED_MULTIPLIER
	recovery_remaining_frames = RECOVERY_FRAMES
	return Vector2(0.0, boosted_speed)


func register_player_hit(velocity: Vector2) -> Vector2:
	if restore_speed <= 0.0:
		return velocity
	var original := restore_speed
	restore_speed = 0.0
	boosted_speed = 0.0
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
	var result := {"sanjeok_club_preparing": preparing, "sanjeok_club_boost_active": restore_speed > 0.0}
	if preparing or recovery_remaining_frames > 0.0:
		result["boss_dash_active"] = false
		result["boss_hit_active"] = true
		result["boss_hit_frame"] = prepare_frame if preparing else mini(7, 3 + int((RECOVERY_FRAMES - recovery_remaining_frames) / 6.0))
	return result


func get_hud_context() -> Dictionary:
	var ready := cooldown_remaining_frames <= 0.0
	var status := "ready" if ready else "charging"
	if cooldown_paused and not ready: status = "paused"
	if preparing or recovery_remaining_frames > 0.0: status = "casting"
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
		}],
	}


func _blocked(context: Dictionary) -> bool:
	return (
		bool(context.get("active_item_boss_skill_cooldown_paused", false))
		or bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("boss_whip_post_stun_active", false))
		or bool(context.get("boss_defeat_active", false))
		or bool(context.get("boss_victory_active", false))
	)

extends RefCounted

# Enemy-only Lv.1 skills. The ambient Stage 2 event owns no part of this state;
# its projectile implementation is shared through an isolated field instance.
const BananaField := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const RoarRenderer := preload("res://scripts/lingpet/lingpet_wild_roar_renderer.gd")
const RoarFxRecipe := preload("res://scripts/lingpet/lingpet_wild_roar_fx_recipe.gd")
const RoarFxQuality := preload("res://scripts/core/battle_render_quality.gd")
const Trigger := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const BANANA_SKILL_ID := "monkey_banana_slice"
const ROAR_SKILL_ID := "monkey_wild_roar"
const BANANA_COOLDOWN_FRAMES := 18.0 * 60.0
const BANANA_WINDUP_FRAMES := 0.45 * 60.0
const BANANA_RECOVERY_FRAMES := 0.30 * 60.0
# Zero-based attack-sheet cell 11 is the first empty hand. The release boundary
# remains the Lv.1 0.45-second windup; cells 0..10 precede it, 11..15 recover.
const BANANA_RELEASE_SHEET_FRAME := 11
const BANANA_ATTACK_SHEET_FRAMES := 16
const BANANA_LAND_SECONDS := 5.0
const BANANA_SLIP_SECONDS := 0.45
const BANANA_SLIP_SPEED := 15.0
const ROAR_COOLDOWN_FRAMES := 27.0 * 60.0
const ROAR_RADIUS := 180.0
# Boss-side roar returns the ball at the Sanjeok club-strike rate. The
# companion catalog's 2.6 boost is a lingpet-side value and was unplayable
# against the player (20 px/frame incoming became 52, twice the rally cap).
const ROAR_SPEED_MULTIPLIER := 1.5
const ROAR_CAST_FRAMES := 0.60 * 60.0
const ROAR_VFX_FRAMES := 1.80 * 60.0
const DEFENSIVE_RETURNS := ["holy_barrier", "horn_strawberry_field", "lingpet_bone_barrier", "adversity_armor", "brick_wall", "trampoline", "campfire"]

var banana_field := BananaField.new()
var banana_cooldown_remaining_frames := BANANA_COOLDOWN_FRAMES
var roar_cooldown_remaining_frames := ROAR_COOLDOWN_FRAMES
var banana_preparing := false
var banana_windup_remaining_frames := 0.0
var banana_recovery_remaining_frames := 0.0
var roar_cast_remaining_frames := 0.0
var roar_vfx_remaining_frames := 0.0
var banana_flash_frames := 0.0
var roar_flash_frames := 0.0
var cooldown_paused := false
var restore_speed := 0.0
var boosted_speed := 0.0
var roar_origin := Vector2.ZERO
var roar_ball_position := Vector2.ZERO
var roar_reflect_direction := Vector2.DOWN
var _roar_renderer := RoarRenderer.new()
# 포효 연출(수호령 산왕호령과 같은 그림책): 발동 번호·연출 전용 시드·마지막 물리 갱신 시각.
var _roar_view: Object = RoarFxRecipe.CastView.new()
var _roar_fx_rng := RandomNumberGenerator.new()
var _roar_serial := 0
var _roar_seed := 0
var _roar_last_update_msec := 0


func _init() -> void:
	_roar_fx_rng.randomize()


func reset() -> void:
	banana_cooldown_remaining_frames = BANANA_COOLDOWN_FRAMES
	roar_cooldown_remaining_frames = ROAR_COOLDOWN_FRAMES
	reset_round()


func reset_round() -> void:
	banana_field.reset()
	banana_preparing = false
	banana_windup_remaining_frames = 0.0
	banana_recovery_remaining_frames = 0.0
	roar_cast_remaining_frames = 0.0
	roar_vfx_remaining_frames = 0.0
	banana_flash_frames = 0.0
	roar_flash_frames = 0.0
	cooldown_paused = false
	restore_speed = 0.0
	boosted_speed = 0.0
	roar_origin = Vector2.ZERO
	roar_ball_position = Vector2.ZERO
	roar_reflect_direction = Vector2.DOWN
	_roar_renderer.hide_effect()


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if not banana_field.prewarm_projectile_assets_step():
		return false
	_roar_renderer.prewarm()
	return true


func get_prewarm_debug_label() -> String:
	return banana_field.get_prewarm_debug_label()


func update(fps_scale: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 1)) != 2:
		reset()
		return {}
	if not bool(context.get("ball_active", false)) or bool(context.get("match_finished", false)) or bool(context.get("waiting_for_serve", false)):
		reset_round()
		return {}
	var step := maxf(0.0, fps_scale)
	_roar_renderer.service_host()
	_roar_last_update_msec = Time.get_ticks_msec()
	banana_recovery_remaining_frames = maxf(0.0, banana_recovery_remaining_frames - step)
	roar_cast_remaining_frames = maxf(0.0, roar_cast_remaining_frames - step)
	roar_vfx_remaining_frames = maxf(0.0, roar_vfx_remaining_frames - step)
	banana_flash_frames = maxf(0.0, banana_flash_frames - step)
	roar_flash_frames = maxf(0.0, roar_flash_frames - step)
	var result := banana_field.update_projectiles(step / 60.0, context, deps)
	cooldown_paused = bool(context.get("active_item_boss_skill_cooldown_paused", false))
	if not cooldown_paused:
		banana_cooldown_remaining_frames = maxf(0.0, banana_cooldown_remaining_frames - step)
		roar_cooldown_remaining_frames = maxf(0.0, roar_cooldown_remaining_frames - step)
	if _blocked(context):
		return result
	_update_banana_skill(step, context, deps)
	result.merge(_try_roar(context, deps), true)
	return result


func _update_banana_skill(step: float, context: Dictionary, deps: Dictionary) -> void:
	if banana_preparing:
		banana_windup_remaining_frames = maxf(0.0, banana_windup_remaining_frames - step)
		if banana_windup_remaining_frames > 0.0:
			return
		banana_preparing = false
		banana_cooldown_remaining_frames = BANANA_COOLDOWN_FRAMES
		banana_flash_frames = 30.0
		if Parry.try_parry(BANANA_SKILL_ID, "파초미끄럼", context, deps):
			return
		banana_recovery_remaining_frames = BANANA_RECOVERY_FRAMES
		var player_position: Vector2 = context.get("player_pos", Vector2(280.0, 690.0))
		var player_size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
		# Land on the floor line under the player (sprite bottom on the field edge),
		# never mid-body: a banana hovering above the feet reads as unsteppable.
		var target := Vector2(player_position.x + player_size.x * 0.5, BananaField.HEIGHT - BananaField.BANANA_SIZE * 0.5)
		target.x = clampf(target.x, 30.0, float(context.get("width", 760.0)) - 30.0)
		banana_field.spawn_enemy_banana(_boss_center(context), target, {
			"land_duration": BANANA_LAND_SECONDS,
			"player_slip_duration": BANANA_SLIP_SECONDS,
			"player_slip_speed": BANANA_SLIP_SPEED,
		}, deps)
	elif banana_cooldown_remaining_frames <= 0.0:
		banana_preparing = true
		banana_windup_remaining_frames = BANANA_WINDUP_FRAMES


func _try_roar(context: Dictionary, deps: Dictionary) -> Dictionary:
	if roar_cooldown_remaining_frames > 0.0 or restore_speed > 0.0:
		return {}
	var velocity: Vector2 = context.get("ball_vel", Vector2.ZERO)
	var position: Vector2 = context.get("ball_pos", Vector2.ZERO)
	var origin := _boss_center(context)
	var to_boss := origin - position
	if velocity.y >= 0.0 or velocity.dot(to_boss) <= 0.0 or to_boss.length_squared() > ROAR_RADIUS * ROAR_RADIUS:
		return {}
	roar_cooldown_remaining_frames = ROAR_COOLDOWN_FRAMES
	roar_flash_frames = 30.0
	if Parry.try_parry(ROAR_SKILL_ID, "산왕호령", context, deps):
		return {}
	restore_speed = velocity.length() * maxf(0.01, float(context.get("ball_impact_boost", 1.0)))
	boosted_speed = restore_speed * ROAR_SPEED_MULTIPLIER
	roar_reflect_direction = Vector2(velocity.x, absf(velocity.y)).normalized()
	roar_origin = origin
	roar_ball_position = position
	roar_cast_remaining_frames = ROAR_CAST_FRAMES
	roar_vfx_remaining_frames = ROAR_VFX_FRAMES
	_roar_serial += 1
	_roar_seed = int(_roar_fx_rng.randi() & 0x7FFFFFFF)
	var audio: Object = deps.get("audio", deps.get("game_audio", null))
	if audio != null and audio.has_method("play_lingpet_wild_roar"):
		audio.play_lingpet_wild_roar()
	return {"ball_vel": roar_reflect_direction * boosted_speed,
		"ball_impact_boost": 1.0, "ball_boost_decay_rate": 1.0, "ball_min_boost": 1.0}


func register_player_hit(velocity: Vector2) -> Vector2:
	if restore_speed <= 0.0:
		return velocity
	var original := restore_speed
	restore_speed = 0.0
	boosted_speed = 0.0
	return velocity.normalized() * original if velocity.length_squared() > 0.0001 else Vector2(0.0, -original)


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


func has_visible_effects() -> bool:
	return banana_field.has_visible_effects() or roar_vfx_remaining_frames > 0.0


func draw_playfield(canvas: CanvasItem, context: Dictionary = {}, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null:
		return
	banana_field.draw_projectiles(canvas, shake_offset)
	# 포효 전에도 연출 호스트를 붙여 둔다(첫 부착은 지연이라 발동 첫 프레임에 붙어 있게).
	_roar_renderer.ensure_host_attached(canvas)
	if roar_vfx_remaining_frames > 0.0:
		_sync_roar_view()
		_roar_renderer.draw_wild_roar(canvas, shake_offset,
			Vector2(float(context.get("width", 760.0)), float(context.get("height", 750.0))),
			_roar_view, 200.0 / 255.0, 120.0 / 255.0)


# 보스 쪽 포효: 보스 몸 가운데에서 플레이어 쪽(아래)으로 쳐 보낸다. 바닥이 없어 흙먼지는 없고, 가속 꼬리는 남기지 않는다.
func _sync_roar_view() -> void:
	_roar_view.serial = _roar_serial
	_roar_view.seed_value = _roar_seed
	_roar_view.elapsed = (ROAR_VFX_FRAMES - roar_vfx_remaining_frames) / 60.0
	_roar_view.duration = ROAR_VFX_FRAMES / 60.0
	_roar_view.origin = roar_origin
	_roar_view.head_offset = Vector2.ZERO
	_roar_view.radius = ROAR_RADIUS
	_roar_view.forward = Vector2.DOWN
	_roar_view.ground = false
	_roar_view.reflected = true
	_roar_view.ball_pos = roar_ball_position
	_roar_view.reflect_dir = roar_reflect_direction
	_roar_view.last_update_msec = _roar_last_update_msec
	_roar_view.quality = RoarFxQuality.effect_scale()


func get_draw_context() -> Dictionary:
	var banana_cast := banana_preparing or banana_recovery_remaining_frames > 0.0
	var banana_frame: int
	if banana_preparing:
		banana_frame = mini(BANANA_RELEASE_SHEET_FRAME - 1, int((BANANA_WINDUP_FRAMES - banana_windup_remaining_frames) * BANANA_RELEASE_SHEET_FRAME / BANANA_WINDUP_FRAMES))
	else:
		banana_frame = mini(BANANA_ATTACK_SHEET_FRAMES - 1, BANANA_RELEASE_SHEET_FRAME + int((BANANA_RECOVERY_FRAMES - banana_recovery_remaining_frames) * (BANANA_ATTACK_SHEET_FRAMES - BANANA_RELEASE_SHEET_FRAME) / BANANA_RECOVERY_FRAMES))
	var result := {"monkey_banana_preparing": banana_preparing,
		"monkey_banana_cast_active": banana_cast, "monkey_banana_cast_frame": banana_frame,
		"monkey_roar_cast_active": roar_cast_remaining_frames > 0.0,
		"monkey_roar_cast_frame": mini(15, int((ROAR_CAST_FRAMES - roar_cast_remaining_frames) / 2.25)),
		"monkey_roar_boost_active": restore_speed > 0.0}
	if banana_cast:
		result["boss_hit_active"] = true
		result["boss_hit_frame"] = banana_frame
		result["boss_dash_active"] = false
	return result


# HUD 범퍼 페이로드(플레이어가 친 공이 카드에 맞음): 산적 레인과 같은 계약, 선택 카드만 준비 + 준비 섬광.
func reset_slot_cooldown(skill_id: String) -> bool:
	match skill_id:
		BANANA_SKILL_ID:
			banana_cooldown_remaining_frames = 0.0
			banana_flash_frames = 30.0
		ROAR_SKILL_ID:
			roar_cooldown_remaining_frames = 0.0
			roar_flash_frames = 30.0
		_:
			return false
	return true


func get_hud_context() -> Dictionary:
	return {"monkey_boss_skill_hud_active": true, "monkey_boss_skill_hud_skills": [
		_hud_skill(BANANA_SKILL_ID, "파초미끄럼", banana_cooldown_remaining_frames, BANANA_COOLDOWN_FRAMES,
			banana_preparing or banana_recovery_remaining_frames > 0.0, banana_flash_frames),
		_hud_skill(ROAR_SKILL_ID, "산왕호령", roar_cooldown_remaining_frames, ROAR_COOLDOWN_FRAMES,
			roar_cast_remaining_frames > 0.0, roar_flash_frames),
	]}


func _hud_skill(skill_id: String, label: String, remaining: float, total: float, casting: bool, flash: float) -> Dictionary:
	var ready := remaining <= 0.0
	var status := "ready" if ready else "charging"
	if cooldown_paused and not ready: status = "paused"
	if casting: status = "casting"
	return {"id": skill_id, "label": label, "name": label,
		"trigger_type": Trigger.TRIGGER_INSTANT, "trigger_label": Trigger.get_label(Trigger.TRIGGER_INSTANT),
		"progress": clampf(1.0 - remaining / total, 0.0, 1.0),
		"cooldown_remaining": remaining / 60.0, "cooldown_total": total / 60.0,
		"sort_remaining": remaining / 60.0, "cooldown_contract": "time", "initial_ready_allowed": false,
		"ready": ready, "used": false, "status": status,
		"flash": clampf(flash / 30.0, 0.0, 1.0), "color": Color(0.86, 0.73, 0.24)}


func _boss_center(context: Dictionary) -> Vector2:
	var position: Vector2 = context.get("boss_pos", Vector2(330.0, 25.0))
	return position + Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0))) * 0.5


func _blocked(context: Dictionary) -> bool:
	return (bool(context.get("active_item_boss_skill_cooldown_paused", false))
		or bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("status_boss_stun_active", false))
		or bool(context.get("active_item_grenade_stun_active", false))
		or bool(context.get("boss_whip_post_stun_active", false))
		or bool(context.get("boss_defeat_active", false))
		or bool(context.get("boss_victory_active", false)))

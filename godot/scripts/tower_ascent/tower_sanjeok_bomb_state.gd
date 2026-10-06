extends RefCounted

const PlayerGrenade := preload("res://scripts/items/active_item_throw_controller.gd")
const Explosion := preload("res://scripts/effects/grenade_explosion_drawer.gd")
const Immunity := preload("res://scripts/stages/common/player_knockback_immunity.gd")
const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const Trigger := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const FireWeather := preload("res://scripts/stages/common/weather_event_state.gd")
const SKILL_ID := "sanjeok_powder_bomb"
const SKILL_NAME := "화약탄 투척"
const COOLDOWN_FRAMES := 20.0 * 60.0
const FUSE_FRAMES := 3.0 * 60.0
const FLIGHT_FRAMES := 60.0
# 피드백28 B7(2026-09-18): 플레이어 폭화탄 예비동작(GRENADE_THROW_WINDUP_MSEC 600ms)과 같은 길이의 준비동작.
# 준비 시작에 play_throw_before, 던질 때 play_throw(플레이어와 같은 소리). 준비 중 보스 손에 폭탄이 보이고 표적은 던지는
# 순간의 플레이어 위치로 정한다(준비동작이 곧 텔). 보스 경직·곤봉과 겹치면 취소(짧은 재시도 대기), 쿨다운 정지면 준비도 멈춘다.
const WINDUP_FRAMES := float(PlayerGrenade.GRENADE_THROW_WINDUP_MSEC) * 60.0 / 1000.0
const WINDUP_CANCEL_RETRY_FRAMES := 2.0 * 60.0
# The throw pose plays this long after release (the boss-hit frames 1-3 of the shared clip).
const THROW_POSE_FRAMES := 24.0
# Where the thrown bomb starts, from the paddle centre and the hitbox centre: the cocked empty fist of
# the high-frame windup (TowerSanjeokHighframeRenderer.BOMB_HAND_POINTS, last cell), beside his head on
# the viewer's right. While the windup plays, the FX host draws the held bomb on each cell's fist.
const RELEASE_HAND_OFFSET := Vector2(23.0, -4.0)
const ARC_HEIGHT := 120.0
const EXPLOSION_RADIUS := PlayerGrenade.GRENADE_EXPLOSION_RADIUS * 0.70
const STUN_FRAMES := 1.2 * 60.0
const KNOCKBACK_VELOCITY := FireWeather.FIRE_PADDLE_KNOCKBACK_VELOCITY
const KNOCKBACK_FRAMES := FireWeather.FIRE_PADDLE_KNOCKBACK_FRAMES
const KNOCKBACK_DECAY := FireWeather.FIRE_PADDLE_KNOCKBACK_DECAY

var cooldown_remaining_frames := COOLDOWN_FRAMES
var cooldown_paused := false
var age_frames := 0.0
var bombs: Array = []
var explosion_zones: Array = []
var throw_remaining_frames := 0.0
var windup_remaining_frames := 0.0
var windup_hand_position := Vector2.ZERO


func reset() -> void:
	cooldown_remaining_frames = COOLDOWN_FRAMES
	reset_round()


func reset_round() -> void:
	bombs.clear()
	explosion_zones.clear()
	age_frames = 0.0
	throw_remaining_frames = 0.0
	windup_remaining_frames = 0.0
	cooldown_paused = false


func update(fps_scale: float, context: Dictionary, deps: Dictionary, club_busy: bool) -> void:
	if int(context.get("current_stage", 1)) != 1:
		reset()
		return
	if not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)) or bool(context.get("boss_defeat_active", false)) or bool(context.get("boss_victory_active", false)):
		reset_round()
		return
	var step := maxf(0.0, fps_scale)
	throw_remaining_frames = maxf(0.0, throw_remaining_frames - step)
	cooldown_paused = bool(context.get("active_item_boss_skill_cooldown_paused", false))
	var cooldown_before := cooldown_remaining_frames
	if not cooldown_paused:
		cooldown_remaining_frames = maxf(0.0, cooldown_remaining_frames - step)
	for zone: Dictionary in explosion_zones:
		zone["duration_frames"] = maxf(0.0, float(zone["duration_frames"]) - step)
	if not explosion_zones.is_empty() and float(explosion_zones[0]["duration_frames"]) <= 0.0:
		explosion_zones.clear()
	# An already thrown bomb keeps burning even if the boss is subsequently stunned.
	if not bombs.is_empty():
		age_frames += step
		var bomb: Dictionary = bombs[0]
		var t := clampf(age_frames / FLIGHT_FRAMES, 0.0, 1.0)
		var start: Vector2 = bomb["start_position"]
		var target: Vector2 = bomb["target_position"]
		bomb["position"] = start.lerp(target, t) + Vector2(0.0, -4.0 * ARC_HEIGHT * t * (1.0 - t))
		bomb["rotation_degrees"] = t * 720.0
		var trail: Array = bomb["trail"]
		trail.append(bomb["position"])
		if trail.size() > 6: trail.pop_front()
		if age_frames >= FUSE_FRAMES - 0.0001:
			bombs.clear()
			_explode(target, context, deps)
		return
	if windup_remaining_frames > 0.0:
		# 준비 중: 경직·곤봉이 끼어들면 취소, 쿨다운 정지면 정지, 아니면 진행해 0 이 되는 프레임에 던진다.
		if club_busy or _boss_disabled(context, deps):
			windup_remaining_frames = 0.0
			cooldown_remaining_frames = WINDUP_CANCEL_RETRY_FRAMES
			return
		# 코덱스 리뷰 P2(2026-09-18): 쿨다운 정지 중에도 손의 폭탄은 움직이는 보스를 따라간다(준비 시간만 멈춘다).
		windup_hand_position = _hand_position(context)
		if cooldown_paused or step <= 0.0:
			return
		windup_remaining_frames = maxf(0.0, windup_remaining_frames - step)
		if windup_remaining_frames <= 0.0:
			_release(context, deps)
		return
	if step <= 0.0 or cooldown_remaining_frames > 0.0 or cooldown_paused or club_busy or _boss_disabled(context, deps):
		return
	windup_remaining_frames = WINDUP_FRAMES
	windup_hand_position = _hand_position(context)
	_play_audio(deps, "play_throw_before")
	# 큰 물리 스텝(캐치업·큰 dt)에서 쿨다운이 스텝 도중 0 이 됐으면 남은 스텝만큼 준비도 진행한다(60fps 에서는 ≤1프레임).
	var leftover := maxf(0.0, step - cooldown_before)
	if leftover > 0.0:
		windup_remaining_frames = maxf(0.0, windup_remaining_frames - leftover)
		if windup_remaining_frames <= 0.0:
			_release(context, deps)


func is_winding_up() -> bool:
	return windup_remaining_frames > 0.0


func get_windup_progress() -> float:
	if windup_remaining_frames <= 0.0:
		return 0.0
	return clampf(1.0 - windup_remaining_frames / WINDUP_FRAMES, 0.0, 1.0)


func _hand_position(context: Dictionary) -> Vector2:
	var boss_pos: Vector2 = context.get("boss_pos", Vector2(330.0, 25.0))
	return boss_pos + Vector2(float(context.get("boss_paddle_width", 100.0)) * 0.5, float(context.get("boss_hitbox_height", 40.0)) * 0.5) + RELEASE_HAND_OFFSET


func _release(context: Dictionary, deps: Dictionary) -> void:
	var start := _hand_position(context)
	cooldown_remaining_frames = COOLDOWN_FRAMES
	if Parry.try_parry(SKILL_ID, SKILL_NAME, context, deps, start): return
	var target := _player_center(context)
	target.x = clampf(target.x, 0.0, float(context.get("width", 760.0)))
	target.y = clampf(target.y, 0.0, float(context.get("height", 750.0)))
	bombs.append({"start_position": start, "target_position": target, "position": start, "rotation_degrees": 0.0, "trail": []})
	age_frames = 0.0
	throw_remaining_frames = THROW_POSE_FRAMES
	_play_audio(deps, "play_throw")


func get_draw_context() -> Dictionary:
	return {"sanjeok_bombs": bombs, "sanjeok_bomb_explosions": explosion_zones, "sanjeok_bomb_fuse_ratio": clampf(age_frames / FUSE_FRAMES, 0.0, 1.0),
		"sanjeok_bomb_windup": {"active": is_winding_up(), "progress": get_windup_progress(), "position": windup_hand_position},
		"sanjeok_bomb_throw_progress": get_throw_progress()}


# Presentation clock for the battle sprite's throw: 0..1 over the THROW_POSE_FRAMES after release,
# -1 when no throw is playing.
func get_throw_progress() -> float:
	if throw_remaining_frames <= 0.0:
		return -1.0
	return clampf(1.0 - throw_remaining_frames / THROW_POSE_FRAMES, 0.0, 1.0)


func get_hud_entry() -> Dictionary:
	var ready := cooldown_remaining_frames <= 0.0
	var status := "ready" if ready else "charging"
	if cooldown_paused and not ready: status = "paused"
	if not bombs.is_empty() or is_winding_up(): status = "casting"
	return {
		"id": SKILL_ID, "label": SKILL_NAME, "name": SKILL_NAME,
		"trigger_type": Trigger.TRIGGER_INSTANT, "trigger_label": Trigger.get_label(Trigger.TRIGGER_INSTANT),
		"progress": 1.0 - cooldown_remaining_frames / COOLDOWN_FRAMES,
		"cooldown_remaining": cooldown_remaining_frames / 60.0, "cooldown_total": 20.0,
		"sort_remaining": cooldown_remaining_frames / 60.0, "cooldown_contract": "time",
		"initial_ready_allowed": false, "ready": ready, "used": false, "status": status,
		"flash": throw_remaining_frames / THROW_POSE_FRAMES, "color": Color(0.90, 0.35, 0.12),
	}


func _explode(center: Vector2, context: Dictionary, deps: Dictionary) -> void:
	explosion_zones.append({"position": center, "radius": EXPLOSION_RADIUS,
		"duration_frames": Explosion.GRENADE_EXPLOSION_DURATION_FRAMES,
		"max_duration_frames": Explosion.GRENADE_EXPLOSION_DURATION_FRAMES,
		"active": true, "source": SKILL_ID, "explosion_style": Explosion.POKHWATAN_EXPLOSION_STYLE})
	_play_audio(deps, "play_sanjeok_bomb_explosion")
	# One center-distance hit at detonation, matching the player's radial grenade.
	if _player_center(context).distance_to(center) > EXPLOSION_RADIUS:
		return
	if Immunity.is_cleanse_immune(deps, context) or Immunity.try_block_player_stun(deps, context, SKILL_ID):
		return
	var status: Object = deps.get("status_effect_state")
	if status != null:
		status.apply_status("player", "stun", STUN_FRAMES, {"source": SKILL_ID, "cleansable": true}, SKILL_ID)
	# The existing stun-bearing immunity gate above covers the whole hit once.
	var movement: Object = deps.get("movement_state")
	if movement != null:
		var offset_x := _player_center(context).x - center.x
		# Exact-center hits push toward open court; do not roll gameplay RNG.
		if is_zero_approx(offset_x): offset_x = float(context.get("width", 760.0)) * 0.5 - center.x
		var direction := -1.0 if offset_x < 0.0 else 1.0
		movement.start_knockback(direction * KNOCKBACK_VELOCITY, KNOCKBACK_FRAMES, KNOCKBACK_DECAY, true, true)


func _boss_disabled(context: Dictionary, deps: Dictionary) -> bool:
	if bool(context.get("active_item_boss_stun_active", false)) or bool(context.get("boss_whip_post_stun_active", false)):
		return true
	for key in ["status_effect_state", "active_item_runtime"]:
		var state: Object = deps.get(key)
		if state != null and state.has_method("get_boss_ai_context"):
			var ai: Dictionary = state.get_boss_ai_context()
			if bool(ai.get("active_item_boss_stun_active", false)) or bool(ai.get("active_item_grenade_stun_active", false)):
				return true
	return false


func _player_center(context: Dictionary) -> Vector2:
	var pos: Vector2 = context.get("player_pos", Vector2(302.5, 680.0))
	var size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
	return pos + size * 0.5


func _play_audio(deps: Dictionary, method: String) -> void:
	var audio: Object = deps.get("audio")
	if audio != null and audio.has_method(method): audio.call(method)

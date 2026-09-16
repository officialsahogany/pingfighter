extends RefCounted

const POWER_SMASH_CONTACT_INTENSITY := 2.0
# 천뢰격 충격파(실플레이 10차, 2026-09-16): 비격이 보스 열로 올라갈 때 공 궤도 양옆의 보스를 바깥쪽으로 살짝 밀친다.
# 보스 패들 아래 SHOCKWAVE_REACH_Y 안에 공이 들어오면, 공 x 에서 패들 중심까지의 방향으로 넉백(비행당 1회).
# 정확히 정면(중심 편차 < SHOCKWAVE_DEADZONE) 이면 밀지 않는다(막기/피격은 그대로).
const SHOCKWAVE_REACH_Y := 150.0
const SHOCKWAVE_SIDE_RANGE := 110.0
const SHOCKWAVE_DEADZONE := 4.0
const SHOCKWAVE_KNOCKBACK_VEL := 6.0
const SHOCKWAVE_FRAMES := 14.0
const SHOCKWAVE_DECAY := 0.85
const SHOCKWAVE_PARTICLES := 8
# 실플레이 11차(2026-09-16): paddle_hit_knockback 만으로는 보스 AI 추적 이동이 같은 프레임에 되밀어 실제로 안 밀렸다.
# 짧은 경직(stun) + 넉백을 status 로 걸어 AI 이동을 그 동안 끊는다(검기파 보스 적중과 같은 경로, 12f 만).
const SHOCKWAVE_STUN_FRAMES := 12.0
const SHOCKWAVE_SOURCE := "thunder_shockwave"

var _shockwave_fired := false
var _shockwave_count := 0
var _shockwave_serial := -1


func reset() -> void:
	_shockwave_fired = false
	_shockwave_serial = -1


func get_shockwave_count() -> int:
	return _shockwave_count


func update_freeze(delta: float, ball_pos: Vector2, context: Dictionary, deps: Dictionary) -> Dictionary:
	var power_state = deps.get("power_state", null)
	if power_state == null:
		return {}
	if not power_state.is_freeze_active():
		return {}

	if power_state.is_freeze_ball_locked():
		ball_pos = power_state.get_freeze_ball_pos()

	var launched: bool = power_state.update_freeze(delta, float(context.get("freeze_duration", 0.0)))
	if launched:
		_trigger_pending_power_hit_anim(context, deps)
		var audio = deps.get("audio", null)
		if audio != null:
			audio.play_power_smash_launch()

		var combo_consumed: int = int(power_state.get_combo_consumed())
		var feedback = deps.get("feedback", null)
		if feedback != null and combo_consumed >= 2:
			# 원본 파워스매싱 파리티: (15 + 콤보*2)프레임 동안 ±(10 + 콤보*2)를
			# 감쇠 없이 유지한다. 기본 감쇠 채널은 진폭에 남은 타이머를 곱해
			# 같은 상수로도 최고 진폭이 1/3 토막 나므로 지속 채널로 보낸다.
			feedback.max_sustained_screen_shake(
				float(15 + combo_consumed * 2) / 60.0,
				10.0 + float(combo_consumed * 2)
			)

	return {
		"ball_pos": ball_pos,
	}


func apply_motion(ball_vel: Vector2, fps_scale: float, context: Dictionary, deps: Dictionary) -> Dictionary:
	var power_state = deps.get("power_state", null)
	if power_state == null:
		return {}
	if power_state.has_method("is_ghost_shot_motion_active") and bool(power_state.is_ghost_shot_motion_active()):
		var scene_value: Variant = context.get("scene", {})
		if scene_value is Dictionary and power_state.has_method("apply_ghost_shot_motion"):
			return power_state.apply_ghost_shot_motion(scene_value, fps_scale, context, deps)
	# 콤보증폭칩: projection/융합/개광결까지 해석된 감쇄 완화 실효값을
	# motion 경로에 전달한다. 여기서 progression 원본을 다시 읽으면 개광결이 탈락한다.
	var initial_boost_decay_reduction := 0.0
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state != null and runtime_perk_state.has_method("get_combo_amplifier_chip_bonus"):
		initial_boost_decay_reduction = float(
			runtime_perk_state.get_combo_amplifier_chip_bonus().get(
				"initial_boost_decay_reduction",
				0.0
			)
		)
	var result := {
		"ball_vel": power_state.apply_motion(
			ball_vel,
			fps_scale,
			float(context.get("gravity_effect", 0.0)),
			float(context.get("boost_duration", 0.0)),
			initial_boost_decay_reduction
		),
	}
	_apply_thunder_shockwave(power_state, context, deps)
	return result


static func _is_boss_status_immune(context: Dictionary, deps: Dictionary) -> bool:
	if bool(context.get("stage2_speed_defense_status_immunity_active", false)) or bool(context.get("stage2_speed_defense_active", false)):
		return true
	var stage2_state: Object = deps.get("stage2_boss_skill_state", null)
	return stage2_state != null and stage2_state.has_method("is_boss_status_immune") and bool(stage2_state.is_boss_status_immune())


static func _cancel_boss_dash(ai_state: Object) -> void:
	if ai_state == null or ai_state.get("boss_dash_active") == null:
		return
	ai_state.set("boss_dash_active", false)
	ai_state.set("boss_dash_timer_frames", 0.0)
	ai_state.set("boss_dash_direction", 0)
	ai_state.set("boss_dash_stun_timer_frames", 0.0)
	ai_state.set("boss_dash_stun_total_frames", 0.0)


# 공 경로(ball_frame_motion_controller.apply_power_motion)에서 매 프레임 호출된다. 비행이 아니면 1회 플래그를 되돌린다.
func _apply_thunder_shockwave(power_state: Object, context: Dictionary, deps: Dictionary) -> void:
	if not (power_state.has_method("is_parabola_active") and bool(power_state.is_parabola_active())):
		_shockwave_fired = false
		return
	# 새 발사 확정 = 발사 세대(begin_activation 마다 +1)가 바뀜. 경과 시간 비교는 1틱짜리 첫 비행 뒤 유휴 프레임 없는
	# 재발사를 놓쳤다(코덱스 리뷰 7fb088672 P2).
	var serial: int = int(power_state.get_activation_serial()) if power_state.has_method("get_activation_serial") else 0
	if serial != _shockwave_serial:
		_shockwave_fired = false
		_shockwave_serial = serial
	if _shockwave_fired:
		return
	var scene_value: Variant = context.get("scene", {})
	if not (scene_value is Dictionary):
		return
	var scene: Dictionary = scene_value
	var ball_pos: Vector2 = scene.get("ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = scene.get("ball_vel", Vector2.ZERO)
	if ball_vel.y >= 0.0:
		return
	var boss_pos: Vector2 = context.get("boss_pos", Vector2.ZERO)
	var boss_width: float = float(context.get("boss_paddle_width", 100.0))
	var boss_height: float = float(context.get("boss_hitbox_height", 40.0))
	var boss_bottom: float = boss_pos.y + boss_height
	if ball_pos.y < boss_pos.y or ball_pos.y > boss_bottom + SHOCKWAVE_REACH_Y:
		return
	var offset: float = boss_pos.x + boss_width * 0.5 - ball_pos.x
	if absf(offset) < SHOCKWAVE_DEADZONE or absf(offset) - boss_width * 0.5 > SHOCKWAVE_SIDE_RANGE:
		return
	var status: Object = deps.get("status_effect_state", null)
	if status == null or not status.has_method("apply_status"):
		return
	# 2층 속도방어 상태이상 면역(코덱스 리뷰 P2, aa17aaa44): 경직은 status 쪽 면역 처리로 지워지지만 대시 취소는 되돌릴 수
	# 없으므로 수락 자체를 건너뛴다(paddle_bounce_boss_post_hit_handler._is_boss_status_immune 와 같은 판정). 비행당 1회는 소진.
	if _is_boss_status_immune(context, deps):
		_shockwave_fired = true
		return
	# 더 센 넉백을 동반한 경직(검기파 보스 적중 등)이 진행 중이면 덮지 않는다.
	if status.has_method("get_status"):
		var current_stun: Dictionary = status.get_status("boss", "stun")
		if not current_stun.is_empty() and absf(float(current_stun.get("knockback_vel", 0.0))) > SHOCKWAVE_KNOCKBACK_VEL:
			_shockwave_fired = true
			return
	status.apply_status("boss", "stun", SHOCKWAVE_STUN_FRAMES, {
		"knockback_vel": signf(offset) * SHOCKWAVE_KNOCKBACK_VEL,
		"knockback_frames": SHOCKWAVE_FRAMES,
		"knockback_decay_per_frame": SHOCKWAVE_DECAY,
		"knockback_stop_threshold": 0.3,
		"knockback_active": true,
		"cleansable": true,
		"source": SHOCKWAVE_SOURCE,
	}, SHOCKWAVE_SOURCE)
	# 보스 대시·후딜은 boss_ai_state.update 에서 경직 분기보다 먼저 반환하므로(코덱스 리뷰 P2, 8f30ed87a) 충격파 수락 시
	# 진행 중인 대시와 후딜을 정리한다(로프 접촉 취소와 같은 규약: 토큰 환불 없음).
	_cancel_boss_dash(deps.get("ai_state", null))
	_shockwave_fired = true
	_shockwave_count += 1
	if power_state.has_method("spawn_particles"):
		power_state.spawn_particles(ball_pos, SHOCKWAVE_PARTICLES, int(power_state.get_combo_consumed()) if power_state.has_method("get_combo_consumed") else 0)


func _trigger_pending_power_hit_anim(context: Dictionary, deps: Dictionary) -> void:
	var animation_state = deps.get("animation_state", null)
	if animation_state == null:
		return
	if not animation_state.has_method("has_player_pending_contact_offset"):
		return
	if not bool(animation_state.has_player_pending_contact_offset()):
		return
	var contact_offset: float = float(animation_state.consume_player_pending_contact_offset())
	animation_state.trigger_player_hit(
		contact_offset,
		bool(context.get("player_has_hit_sprite", false)),
		float(context.get("player_hit_anim_duration", 0.40)),
		POWER_SMASH_CONTACT_INTENSITY
	)

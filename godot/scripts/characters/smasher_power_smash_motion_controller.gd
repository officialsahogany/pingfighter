extends RefCounted

const POWER_SMASH_CONTACT_INTENSITY := 2.0
# 천뢰격 충격파(실플레이 10차, 2026-09-16): 비격이 보스 열로 올라갈 때 공 궤도 양옆의 보스를 바깥쪽으로 살짝 밀친다.
# 보스 패들 아래 SHOCKWAVE_REACH_Y 안에 공이 들어오면, 공 x 에서 패들 중심까지의 방향으로 넉백(비행당 1회).
# 정면(중심 편차 < SHOCKWAVE_DEADZONE)도 민다(실플레이 12차, 2026-09-17: 보스가 공에 맞춰 선 뒤라 옛 정면 제외가
# 사실상 매번 걸려 100% 가드). 정면이면 공의 x 속도 방향, 그것도 0 이면 벽에서 먼 쪽으로 민다.
const SHOCKWAVE_REACH_Y := 260.0
const SHOCKWAVE_SIDE_RANGE := 110.0
const SHOCKWAVE_DEADZONE := 4.0
# 사용자 결정(2026-09-17): 경직 없이 넉백만. 비경직 넉백은 같은 프레임의 보스 AI 추적이 되밀므로(실플레이 11차, 6px/f 는
# 체감 0) 보스 가드 넉백 최고 단계(2.4×7.5=18px/f)에 준하는 16px/f 로 올려 추적을 뚫고 밀리게 한다. 순수 누적 ≈ 105px.
const SHOCKWAVE_KNOCKBACK_VEL := 16.0
const SHOCKWAVE_FRAMES := 24.0
const SHOCKWAVE_DECAY := 0.85
const SHOCKWAVE_PARTICLES := 8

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
	if absf(offset) - boss_width * 0.5 > SHOCKWAVE_SIDE_RANGE:
		return
	var push_dir: float = signf(offset)
	if absf(offset) < SHOCKWAVE_DEADZONE:
		push_dir = signf(ball_vel.x)
		if push_dir == 0.0:
			var field_width: float = float(context.get("width", 760.0))
			push_dir = 1.0 if boss_pos.x + boss_width * 0.5 < field_width * 0.5 else -1.0
	var ai_state: Object = deps.get("ai_state", null)
	if ai_state == null or not ai_state.has_method("start_paddle_hit_knockback"):
		return
	# 2층 속도방어 상태이상 면역(코덱스 리뷰 P2, aa17aaa44): 보스 가드 넉백과 같은 판정으로 수락 자체를 건너뛴다
	# (대시 취소는 면역 처리로 되돌릴 수 없다). 비행당 1회는 소진.
	if _is_boss_status_immune(context, deps):
		_shockwave_fired = true
		return
	# 경직(검기파 보스 적중 등)이 진행 중이면 AI 가 경직 분기에서 먼저 반환해 넉백이 얼었다가 뒤늦게 재개되므로 건너뛴다.
	var status: Object = deps.get("status_effect_state", null)
	if status != null and status.has_method("get_status") and not (status.get_status("boss", "stun") as Dictionary).is_empty():
		_shockwave_fired = true
		return
	# 더 센 넉백이 진행 중이면 호출 자체를 건너뛴다(start_ 는 replace=false 여도 타이머를 max 로 늘린다; 코덱스 리뷰 P2).
	var current_vel: float = float(ai_state.get("paddle_hit_knockback_vel")) if ai_state.get("paddle_hit_knockback_vel") != null else 0.0
	var current_timer: float = float(ai_state.get("paddle_hit_knockback_timer")) if ai_state.get("paddle_hit_knockback_timer") != null else 0.0
	if current_timer > 0.0 and absf(current_vel) > SHOCKWAVE_KNOCKBACK_VEL:
		_shockwave_fired = true
		return
	ai_state.start_paddle_hit_knockback(push_dir * SHOCKWAVE_KNOCKBACK_VEL, SHOCKWAVE_FRAMES, SHOCKWAVE_DECAY, false)
	# 보스 대시·후딜은 boss_ai_state.update 에서 넉백 적용보다 먼저 반환하므로(코덱스 리뷰 P2, 8f30ed87a) 충격파 수락 시
	# 진행 중인 대시와 후딜을 정리한다(로프 접촉 취소와 같은 규약: 토큰 환불 없음).
	_cancel_boss_dash(ai_state)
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

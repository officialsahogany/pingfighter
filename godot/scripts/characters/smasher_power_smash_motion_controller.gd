extends RefCounted

const POWER_SMASH_CONTACT_INTENSITY := 2.0
# 천뢰격 충격파(실플레이 10차, 2026-09-16): 비격이 보스 열로 올라갈 때 공 궤도 양옆의 보스를 바깥쪽으로 살짝 밀친다.
# 보스 패들 아래 SHOCKWAVE_REACH_Y 안에 공이 들어오면, 공 x 에서 패들 중심까지의 방향으로 넉백(비행당 1회).
# 정면도 민다(실플레이 12차, 2026-09-17: 보스가 공에 맞춰 선 뒤라 옛 정면 제외(중심 편차 < 4)가 사실상 매번 걸려
# 100% 가드). 방향: 공이 옆으로 가면 그 반대쪽(경로 밖), 수직이면 보스가 있는 쪽, 정면 수직이면 벽에서 먼 쪽.
# 실플레이 13차(2026-09-17): 260px 는 너무 멀리서 걸리고 24f 미끄러짐(실전투 213~550px)은 사기 → 보스 바로 아래
# (150px, 접촉 7~11f 전)에서만, 짧게(18px/f · 10f · 0.85, 적용 틱에 한 번 감쇠 → 접촉까지 ≈ 57~78px, 실전투 72Hz 실측
# 57.5~68.4). 정면 가드 자세에선 느린 공만 가드 폭(69.3 = 패들 50 + 공 14.3 + 패딩 5) 밖으로 나가고 빠른 공은 대개 막는다 =
# "살짝 + 운"(코덱스 실전투 가드 22/24 → 13/24). 보스가 대시·후딜 중이면 충격파를 걸지 않는다(대시가 닿으면 가드).
const SHOCKWAVE_REACH_Y := 150.0
const SHOCKWAVE_SIDE_RANGE := 110.0
const SHOCKWAVE_SIDE_DRIFT_EPS := 0.5
# 사용자 결정(2026-09-17): 경직 없이 넉백만. paddle_hit_knockback 은 같은 update 에서 AI 추적(가속 2.1/f, 최고 16.6/f)이
# 이어져 감쇠 중 되밀려 대부분 가드했다(코덱스 리뷰 b9ca7bdf9: 24조건 중 23 가드). 그래서 넉백을 status "slip"
# (경직 아님: 별·스킬 차단 없음)으로 걸어 미끄러지는 동안 추적을 끊는다.
const SHOCKWAVE_KNOCKBACK_VEL := 18.0
const SHOCKWAVE_FRAMES := 10.0
const SHOCKWAVE_DECAY := 0.85
const SHOCKWAVE_PARTICLES := 8
const SHOCKWAVE_SOURCE := "thunder_shockwave"
# 실플레이 15차(2026-09-17): "충격파가 걸리면 100% 득점" → 보스가 일정 확률로 버틴다(브레이스). 비행당 1회 굴림
# (GRT-011: 기회당 한 번, 프레임마다 굴리지 않는다), 버티면 그 비행의 충격파는 소진되고 보스는 제자리에서 가드 자세를
# 지킨다. 전역 RNG(게임플레이 난수). 씰은 boss_brace_chance 를 0/1 로 고정한다.
const SHOCKWAVE_BOSS_BRACE_CHANCE := 0.4
const SHOCKWAVE_BRACE_PARTICLES := 3

var _shockwave_fired := false
var _shockwave_count := 0
var _shockwave_brace_count := 0
var _shockwave_serial := -1
var boss_brace_chance: float = SHOCKWAVE_BOSS_BRACE_CHANCE


func reset() -> void:
	_shockwave_fired = false
	_shockwave_serial = -1


func get_shockwave_count() -> int:
	return _shockwave_count


func get_shockwave_brace_count() -> int:
	return _shockwave_brace_count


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


# 보스 대시·후딜 중(boss_ai_state.update 가 미끄러짐 분기보다 먼저 반환)이면 충격파를 걸지 않는다 — 실플레이 13차:
# "보스가 대시했을 때는 운 좋으면 가드". 옛 대시 정리(aa17aaa44)는 폐기.
static func _is_boss_dash_or_recovery(ai_state: Object) -> bool:
	if ai_state == null or ai_state.get("boss_dash_active") == null:
		return false
	return bool(ai_state.get("boss_dash_active")) or float(ai_state.get("boss_dash_stun_timer_frames")) > 0.0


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
	# 미는 방향(코덱스 실전투 프로브 2026-09-17: 사선 공은 보스를 공 진행 쪽으로 밀면 벽에 눌려 경로에 남아 가드 12/12):
	# 공이 옆으로 가면 그 반대쪽(공이 온 쪽, 경로 밖), 수직이면 보스가 있는 쪽(공에서 멀어짐), 정면 수직이면 벽에서 먼 쪽.
	var push_dir: float = -signf(ball_vel.x) if absf(ball_vel.x) > SHOCKWAVE_SIDE_DRIFT_EPS else signf(offset)
	if push_dir == 0.0:
		var field_width: float = float(context.get("width", 760.0))
		push_dir = 1.0 if boss_pos.x + boss_width * 0.5 < field_width * 0.5 else -1.0
	var status: Object = deps.get("status_effect_state", null)
	if status == null or not status.has_method("apply_status"):
		return
	# 2층 속도방어 상태이상 면역(코덱스 리뷰 P2, aa17aaa44): 보스 가드 넉백과 같은 판정으로 수락 자체를 건너뛴다
	# (대시 취소는 면역 처리로 되돌릴 수 없다). 비행당 1회는 소진.
	if _is_boss_status_immune(context, deps):
		_shockwave_fired = true
		return
	# 경직(검기파 보스 적중 등)이 진행 중이면 AI 가 경직 분기에서 먼저 반환해 미끄러짐이 얼었다가 뒤늦게 재개되므로 건너뛴다.
	if not (status.get_status("boss", "stun") as Dictionary).is_empty():
		_shockwave_fired = true
		return
	# 더 센 미끄러짐이 진행 중이면 덮지 않는다.
	var current_slip: Dictionary = status.get_status("boss", "slip")
	if not current_slip.is_empty() and absf(float(current_slip.get("knockback_vel", 0.0))) > SHOCKWAVE_KNOCKBACK_VEL:
		_shockwave_fired = true
		return
	# 보스 대시·후딜 중이면 걸지 않는다(비행당 1회 소진 → 대시가 닿으면 가드).
	if _is_boss_dash_or_recovery(deps.get("ai_state", null)):
		_shockwave_fired = true
		return
	# 보스 브레이스: 비행당 한 번 굴려 확률만큼 버틴다(밀리지 않음 = 가드 기회). 굴림은 여기 한 곳, 소진으로 재굴림 없음.
	if boss_brace_chance > 0.0 and randf() < boss_brace_chance:
		_shockwave_fired = true
		_shockwave_brace_count += 1
		if power_state.has_method("spawn_particles"):
			power_state.spawn_particles(Vector2(boss_pos.x + boss_width * 0.5, boss_bottom), SHOCKWAVE_BRACE_PARTICLES, 0)
		return
	status.apply_status("boss", "slip", SHOCKWAVE_FRAMES, {
		"knockback_vel": push_dir * SHOCKWAVE_KNOCKBACK_VEL,
		"knockback_frames": SHOCKWAVE_FRAMES,
		"knockback_decay_per_frame": SHOCKWAVE_DECAY,
		"knockback_stop_threshold": 0.3,
		"knockback_active": true,
		"cleansable": true,
	}, SHOCKWAVE_SOURCE)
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

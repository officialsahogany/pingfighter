extends RefCounted

# Stage 1 Dalji sprite contract:
# - Walk: 8 frames per direction, separate left/right sheets, 4x2 grid, cell 344x384.
# - Idle: 8-frame breathing loop, 4x2 grid, cell 384x512, 250 ms / cell (~2.0 s loop).
# - Ball-contact hit: attack sheet, 8-frame 4x2 grid, cell 384x512.
#   F5 (index 4) is the contact apex, so approaching balls trigger a short
#   anticipation window before the actual paddle collision.
const SPRITE_FRAME_COUNT := 8
const SPRITE_ANIMATION_SPEED := 0.10
const HIT_ANIM_DURATION := 0.60
const HIT_FRAME_COUNT := 8
const HIT_FRAME_SPEED := 0.075
const IDLE_FRAME_COUNT := 8
const IDLE_FRAME_SPEED := 0.25
const STATIONARY_VELOCITY_THRESHOLD := 0.2
const ATTACK_X_TOLERANCE_EXTRA := 12.0

# --- 피격 바디 플래시(과노출) 포락 -------------------------------------------
# 접촉 지점 이펙트(impact_effects_renderer)와 별개로, 보스 스프라이트 "본체"가
# 맞는 순간 하얗게 타오르는 반응. 부드러운 감쇠가 아니라 60Hz 스텝으로 끊어서
# 내려간다("짧고 날카롭게, 프레임 단위로"). 스텝 폭을 실제 프레임 시간이 아니라
# 고정 60Hz 로 두는 이유는 고주사율 모니터에서 지속이 짧아지지 않게 하기
# 위해서다(GRT-002 페이싱 트랩).
#
# 값은 "있다"가 아니라 "보이는가"가 기준이다. peak x curve[i] 가 셰이더
# flash_strength 로 그대로 들어가고, 셰이더는 s 만큼 틴트로 lerp 한 뒤
# s^2 * 0.30 을 더한다. 실측 표는 boss_hit_flash_visual_smoke.gd 가 출력한다.
const DAMAGE_FLASH_STEP_SEC := 1.0 / 60.0
const DAMAGE_FLASH_TIER_NORMAL := 0
const DAMAGE_FLASH_TIER_DRIVE := 1
const DAMAGE_FLASH_TIER_POWER := 2
const DAMAGE_FLASH_PEAK_NORMAL := 0.62
const DAMAGE_FLASH_PEAK_DRIVE := 0.82
const DAMAGE_FLASH_PEAK_POWER := 1.0
const DAMAGE_FLASH_CURVE_NORMAL := [1.0, 1.0, 0.55, 0.24, 0.08]
const DAMAGE_FLASH_CURVE_DRIVE := [1.0, 1.0, 1.0, 0.70, 0.42, 0.20, 0.07]
const DAMAGE_FLASH_CURVE_POWER := [1.0, 1.0, 1.0, 1.0, 0.84, 0.60, 0.38, 0.22, 0.10]

# facing: -1 = left, 1 = right (0 means "no facing yet" -> defaults to right).
var sprite_frame := 0
var sprite_timer := 0.0
var facing := 1
var is_walking := false
var idle_frame := 0
var idle_timer := 0.0
var hit_active := false
var hit_timer := 0.0
var hit_frame := 0
var hit_frame_timer := 0.0
# The step length and count the hit clock last ran with (they come from the
# per-frame context), so a high-frame sheet can read a continuous progress.
var hit_frame_speed_used := HIT_FRAME_SPEED
var hit_frame_count_used := HIT_FRAME_COUNT
var hit_facing := 1
var attack_anticipation_latched := false
# -1 = 플래시 없음. 그 외에는 DAMAGE_FLASH_TIER_* 단계.
# 스텝은 부동소수 나눗셈(floor(elapsed / step))이 아니라 정수 카운터로 센다.
# 1/60 을 반복 누산한 뒤 나누면 k 스텝째가 k - epsilon 으로 떨어져 프레임이
# 하나씩 밀리거나 겹친다.
var damage_flash_tier := -1
var damage_flash_step_index := 0
var damage_flash_step_accum := 0.0


func reset() -> void:
	sprite_frame = 0
	sprite_timer = 0.0
	facing = 1
	is_walking = false
	idle_frame = 0
	idle_timer = 0.0
	hit_active = false
	hit_timer = 0.0
	hit_frame = 0
	hit_frame_timer = 0.0
	hit_facing = 1
	attack_anticipation_latched = false
	damage_flash_tier = -1
	damage_flash_step_index = 0
	damage_flash_step_accum = 0.0


func update(delta: float, context: Dictionary) -> void:
	_maybe_trigger_anticipated_hit(context)
	_update_sprite_animation(delta, context)
	_update_hit_animation(delta, context)
	_update_damage_flash(delta)


func trigger_hit(
	boss_vel: float,
	has_hit_texture: bool,
	hit_duration: float = HIT_ANIM_DURATION,
	start_frame: int = 0
) -> void:
	if not has_hit_texture or hit_active:
		return
	hit_active = true
	hit_frame = int(clamp(start_frame, 0, HIT_FRAME_COUNT - 1))
	hit_timer = max(HIT_FRAME_SPEED, hit_duration - float(hit_frame) * HIT_FRAME_SPEED)
	hit_frame_timer = 0.0
	hit_facing = -1 if boss_vel < 0.0 else 1


## 공이 보스 패들에 닿은 순간의 바디 플래시 점화.
## tier: 0 = 일반 타격, 1 = 드라이브, 2 = 파워 스매시.
## 재점화 규칙 - 항상 새 단계로 리스타트한다. 보스 피격은
## BOSS_COLLISION_COOLDOWN_FRAMES(10프레임) 쿨다운을 거치므로 가장 긴 파워
## 포락(9프레임)보다 촘촘히 다시 들어올 수 없다. 즉 "약한 타격이 강한 플래시를
## 조기에 덮어쓴다"는 상황은 볼 경로에서 발생하지 않는다.
func trigger_damage_flash(tier: int) -> void:
	damage_flash_tier = clampi(tier, DAMAGE_FLASH_TIER_NORMAL, DAMAGE_FLASH_TIER_POWER)
	damage_flash_step_index = 0
	damage_flash_step_accum = 0.0


func is_damage_flash_active() -> bool:
	return damage_flash_tier >= 0


## 현재 프레임에 셰이더로 들어갈 0~1 세기. 비활성이면 정확히 0.0.
func get_damage_flash_strength() -> float:
	if damage_flash_tier < 0:
		return 0.0
	var curve: Array = get_damage_flash_curve(damage_flash_tier)
	if damage_flash_step_index < 0 or damage_flash_step_index >= curve.size():
		return 0.0
	return clampf(
		get_damage_flash_peak(damage_flash_tier) * float(curve[damage_flash_step_index]),
		0.0,
		1.0
	)


func get_damage_flash_step_index() -> int:
	return damage_flash_step_index


static func get_damage_flash_curve(tier: int) -> Array:
	if tier == DAMAGE_FLASH_TIER_POWER:
		return DAMAGE_FLASH_CURVE_POWER
	if tier == DAMAGE_FLASH_TIER_DRIVE:
		return DAMAGE_FLASH_CURVE_DRIVE
	return DAMAGE_FLASH_CURVE_NORMAL


static func get_damage_flash_peak(tier: int) -> float:
	if tier == DAMAGE_FLASH_TIER_POWER:
		return DAMAGE_FLASH_PEAK_POWER
	if tier == DAMAGE_FLASH_TIER_DRIVE:
		return DAMAGE_FLASH_PEAK_DRIVE
	return DAMAGE_FLASH_PEAK_NORMAL


func _update_damage_flash(delta: float) -> void:
	if damage_flash_tier < 0:
		return
	var step_count: int = get_damage_flash_curve(damage_flash_tier).size()
	damage_flash_step_accum += max(0.0, delta)
	while damage_flash_step_accum >= DAMAGE_FLASH_STEP_SEC:
		damage_flash_step_accum -= DAMAGE_FLASH_STEP_SEC
		damage_flash_step_index += 1
		if damage_flash_step_index >= step_count:
			damage_flash_tier = -1
			damage_flash_step_index = 0
			damage_flash_step_accum = 0.0
			return


func get_draw_context() -> Dictionary:
	return {
		"boss_sprite_frame": sprite_frame,
		"boss_facing": facing,
		"boss_is_walking": is_walking,
		"boss_idle_frame": idle_frame,
		"boss_hit_active": hit_active,
		"boss_hit_frame": hit_frame,
		"boss_hit_progress": get_hit_progress(),
		"boss_hit_facing": hit_facing,
		"boss_hit_flash_active": damage_flash_tier >= 0,
		"boss_hit_flash_strength": get_damage_flash_strength(),
		"boss_hit_flash_tier": damage_flash_tier,
	}


func _update_sprite_animation(delta: float, context: Dictionary) -> void:
	if not bool(context.get("boss_has_sprite", false)):
		return

	var boss_vel: float = float(context.get("boss_vel", 0.0))
	var threshold: float = float(context.get("boss_stationary_velocity_threshold", STATIONARY_VELOCITY_THRESHOLD))
	if abs(boss_vel) > threshold:
		facing = -1 if boss_vel < 0.0 else 1
		is_walking = true
		sprite_timer += delta
		var animation_speed: float = float(context.get("boss_sprite_animation_speed", SPRITE_ANIMATION_SPEED))
		if sprite_timer >= animation_speed:
			sprite_timer -= animation_speed
			sprite_frame = (sprite_frame + 1) % max(1, int(context.get("boss_sprite_frame_count", SPRITE_FRAME_COUNT)))
		idle_timer = 0.0
		idle_frame = 0
	else:
		is_walking = false
		sprite_timer = 0.0
		sprite_frame = 0
		idle_timer += delta
		var idle_speed: float = float(context.get("boss_idle_frame_speed", IDLE_FRAME_SPEED))
		if idle_timer >= idle_speed:
			idle_timer -= idle_speed
		idle_frame = (idle_frame + 1) % max(1, int(context.get("boss_idle_frame_count", IDLE_FRAME_COUNT)))


func _maybe_trigger_anticipated_hit(context: Dictionary) -> void:
	if not bool(context.get("ball_active", false)):
		attack_anticipation_latched = false
		return

	var ball_vel: Vector2 = _get_vector2(context, "ball_vel", Vector2.ZERO)
	if ball_vel.y >= 0.0:
		attack_anticipation_latched = false
		return
	if attack_anticipation_latched or hit_active:
		return
	if not bool(context.get("boss_has_hit_sprite", false)):
		return
	if float(context.get("boss_collision_cooldown", 0.0)) > 0.0:
		return

	var ball_pos: Vector2 = _get_vector2(context, "ball_pos", Vector2.ZERO)
	var boss_pos: Vector2 = _get_vector2(context, "boss_pos", Vector2.ZERO)
	var ball_size: float = float(context.get("ball_size", 28.6))
	var boss_hitbox_height: float = float(context.get("boss_hitbox_height", 40.0))
	var vertical_gap: float = (ball_pos.y - ball_size * 0.5) - (boss_pos.y + boss_hitbox_height)
	if vertical_gap < 0.0:
		return

	var impact_boost: float = max(0.01, float(context.get("ball_impact_boost", 1.0)))
	var upward_speed: float = max(0.01, -ball_vel.y * impact_boost)
	var frames_to_contact: float = vertical_gap / upward_speed
	var start_frame: int = _get_anticipatory_start_frame(frames_to_contact)
	if start_frame < 0:
		return

	var future_ball_center_x: float = ball_pos.x + ball_vel.x * impact_boost * frames_to_contact
	var boss_paddle_width: float = float(context.get("boss_paddle_width", 100.0))
	var boss_center_x: float = boss_pos.x + boss_paddle_width * 0.5
	var x_tolerance: float = (boss_paddle_width + ball_size) * 0.5 + ATTACK_X_TOLERANCE_EXTRA
	if abs(future_ball_center_x - boss_center_x) > x_tolerance:
		return

	trigger_hit(float(context.get("boss_vel", 0.0)), true, HIT_ANIM_DURATION, start_frame)
	attack_anticipation_latched = hit_active


func _get_anticipatory_start_frame(frames_to_contact: float) -> int:
	if frames_to_contact >= 16.0 and frames_to_contact <= 20.0:
		return 0
	if frames_to_contact >= 12.0 and frames_to_contact < 16.0:
		return 1
	if frames_to_contact >= 8.0 and frames_to_contact < 12.0:
		return 2
	if frames_to_contact >= 4.0 and frames_to_contact < 8.0:
		return 3
	if frames_to_contact >= 0.0 and frames_to_contact < 4.0:
		return 4
	return -1


## 0..1 through the whole contact swing, continuous between the integer frames.
func get_hit_progress() -> float:
	if not hit_active:
		return 0.0
	var speed := maxf(0.0001, hit_frame_speed_used)
	var count := maxi(1, hit_frame_count_used)
	return clampf((float(hit_frame) + clampf(hit_frame_timer / speed, 0.0, 1.0)) / float(count), 0.0, 1.0)


func _update_hit_animation(delta: float, context: Dictionary) -> void:
	if not hit_active:
		return
	hit_frame_timer += delta
	var hit_frame_speed: float = float(context.get("boss_hit_frame_speed", HIT_FRAME_SPEED))
	hit_frame_speed_used = hit_frame_speed
	hit_frame_count_used = max(1, int(context.get("boss_hit_frame_count", HIT_FRAME_COUNT)))
	if hit_frame_timer >= hit_frame_speed:
		hit_frame_timer -= hit_frame_speed
		hit_frame += 1
		if hit_frame >= max(1, int(context.get("boss_hit_frame_count", HIT_FRAME_COUNT))):
			hit_active = false
			hit_timer = 0.0
			hit_frame = 0
			hit_frame_timer = 0.0


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback

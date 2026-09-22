extends RefCounted

# 벽 뱅크샷 레인(2026-09-22): 타격 지점에서 목표 벽까지 포물선(벽쪽 커브)으로 날아가 첫 벽 반사에서
# +30% 가속해 보스 쪽으로 튀어 오르고, 보스가 가드하면 타격 전 속도로 되돌린다. 달지 비전 · 연환팽이
# (dalji_vision_chosik_state)의 팽이 타격 레인을 추출한 것으로, 세린 월영참/혈영참 검기 타격이 같은 레인을
# 공유한다(사용자 요청 2026-09-22 "연환팽이와 동일한 메커니즘"). 소유자(달지 상태·세린 런타임)는 이 객체를
# 하나씩 들고 같은 이름의 메서드로 위임하며, 공 경로(프레임 모션 커브·벽 반사·보스 가드 복원·캡 창)는
# BANK_SHOT_OWNER_DEP_KEYS 의 소유자를 차례로 조회한다. 상수는 연환팽이 착지값 그대로다.
# 굴곡 강도(2026-09-22 사용자 요청 "중앙은 직선, 가장자리로 갈수록 굴곡이 심해짐"): arm() 에 직선 기준 방향과
# curve_strength(0~1)를 주면 매 프레임 방향이 그 기준 방향과 순수 연환팽이 커브 사이를 slerp 로 섞는다.
# 1.0 = 연환팽이 그대로(달지 기본값), 작을수록 원래 발사 방향에 가깝다. 벽 가속 배율도 arm() 에서 낮출 수 있어
# "발사 속도 × 벽 배율 = 원래 타격 속도" 불변식을 강도와 무관하게 유지한다.

const WALL_REBOUND_SPEED_MULT := 1.30
const WALL_REBOUND_UPWARD_RATIO_MIN := 0.36
const WALL_REBOUND_UPWARD_RATIO_MAX := 0.68
const WALL_BOOST_PENDING_FRAMES := 120.0
const BOOSTED_BALL_SPEED_CAP_FRAMES := 240.0
const WALLWARD_CURVE_VERTICAL_RATIO := 0.85
const WALLWARD_CURVE_ESTIMATED_X_RATIO := 0.82
const WALLWARD_CURVE_MIN_FRAMES := 10.0
const WALLWARD_CURVE_MAX_FRAMES := 80.0
# 연환팽이 원본 규칙: 타격 지점이 세로 중앙(750/2)보다 위면 아래로 파고들었다가 올라오고, 아래면 위로 솟았다가
# 벽으로 내려꽂힌다. 필드 높이는 소유자 컨텍스트마다 달라 원본 리터럴을 유지한다.
const FIELD_MID_Y := 375.0
# 공 경로가 조회하는 소유자 deps 키. 새 소유자는 같은 메서드 5종(apply_wallward_curve /
# consume_wall_rebound_speed_boost / advance_ball_motion_modifiers / get_boosted_ball_speed_cap /
# consume_boss_guard_wall_speed_restore_effective_speed)을 노출하고 여기 등재한다.
const BANK_SHOT_OWNER_DEP_KEYS: Array[String] = ["dalji_vision_chosik_state", "viper_skill_runtime"]

var _pending_wall_boost_side := ""
var _pending_wall_boost_frames := 0.0
var _pending_wall_upward_ratio := WALL_REBOUND_UPWARD_RATIO_MIN
var _pending_pre_hit_speed := 0.0
var _wall_curve_vertical_sign := 1.0
var _wall_curve_elapsed_frames := 0.0
var _wall_curve_duration_frames := WALLWARD_CURVE_MIN_FRAMES
var _boosted_ball_speed_cap := 0.0
var _boosted_ball_speed_cap_frames := 0.0
var _boss_guard_restore_effective_speed := 0.0
var _base_direction := Vector2.ZERO
var _curve_strength := 1.0
var _wall_rebound_mult := WALL_REBOUND_SPEED_MULT


static func owners(deps: Dictionary, method_name: String) -> Array:
	var found: Array = []
	for key: String in BANK_SHOT_OWNER_DEP_KEYS:
		var owner: Object = deps.get(key, null)
		if owner != null and owner.has_method(method_name):
			found.append(owner)
	return found


# 타격 → 벽쪽 커브 시작. launch_speed 는 소유자가 이미 배율을 적용한 발사 속도, pre_hit_speed 는 타격 직전 속도
# (첫 접촉 것만 보존: 두 번째 접촉이 벽 전에 와도 보스 가드가 누적 가속을 한 번에 걷어낸다). 반환값은 발사 방향.
# vertical_sign_override: 0 이면 연환팽이 규칙(타격 높이로 결정), -1 이면 항상 솟았다가 벽으로 내려꽂힘, +1 이면 그 반대.
# base_direction/curve_strength: 직선 기준 방향과 굴곡 강도(0~1). 기본(ZERO/1.0)은 연환팽이 순수 커브.
# wall_rebound_mult: 0 이면 기본 +30%. 강도에 맞춰 낮추면 첫 벽 반사 뒤 속도가 원래 타격 속도와 같아진다.
func arm(target_side: String, launch_speed: float, pre_hit_speed: float, upward_ratio: float, origin: Vector2, field_width: float, vertical_sign_override: float = 0.0, base_direction: Vector2 = Vector2.ZERO, curve_strength: float = 1.0, wall_rebound_mult: float = 0.0) -> Vector2:
	var side := "left" if target_side == "left" else "right"
	var speed := maxf(0.0, launch_speed)
	if _pending_pre_hit_speed <= 0.001:
		_pending_pre_hit_speed = maxf(0.0, pre_hit_speed)
	_pending_wall_boost_side = side
	_pending_wall_boost_frames = WALL_BOOST_PENDING_FRAMES
	_pending_wall_upward_ratio = clampf(upward_ratio, WALL_REBOUND_UPWARD_RATIO_MIN, WALL_REBOUND_UPWARD_RATIO_MAX)
	_wall_curve_vertical_sign = signf(vertical_sign_override) if absf(vertical_sign_override) > 0.0 else (1.0 if origin.y < FIELD_MID_Y else -1.0)
	_base_direction = base_direction.normalized() if base_direction.length_squared() > 0.0001 else Vector2.ZERO
	_curve_strength = clampf(curve_strength, 0.0, 1.0)
	_wall_rebound_mult = maxf(1.0, wall_rebound_mult) if wall_rebound_mult > 0.0 else WALL_REBOUND_SPEED_MULT
	_wall_curve_elapsed_frames = 0.0
	var target_wall_x := 0.0 if side == "left" else maxf(1.0, field_width)
	var distance_to_wall := absf(target_wall_x - origin.x)
	_wall_curve_duration_frames = clampf(
		distance_to_wall / maxf(0.001, speed * WALLWARD_CURVE_ESTIMATED_X_RATIO),
		WALLWARD_CURVE_MIN_FRAMES,
		WALLWARD_CURVE_MAX_FRAMES
	)
	open_boosted_ball_speed_cap(speed)
	return blended_direction(side, 0.0)


func apply_wallward_curve(ball_vel: Vector2, fps_scale: float) -> Vector2:
	if _pending_wall_boost_side == "" or _pending_wall_boost_frames <= 0.0:
		return ball_vel
	var speed := ball_vel.length()
	if speed <= 0.001:
		return ball_vel
	_wall_curve_elapsed_frames = minf(
		_wall_curve_duration_frames,
		_wall_curve_elapsed_frames + maxf(0.0, fps_scale)
	)
	var progress := clampf(
		_wall_curve_elapsed_frames / maxf(0.001, _wall_curve_duration_frames),
		0.0,
		1.0
	)
	return blended_direction(_pending_wall_boost_side, progress) * speed


# 첫 벽 반사: 일반 벽 리졸버가 감쇠한 뒤 호출되며, 벽 직전 속도에서 +30% 를 새로 만든다. 반대쪽 벽은 무시.
func consume_wall_rebound_speed_boost(ball_vel: Vector2, side: String, pre_wall_speed: float = -1.0, impact_boost: float = 1.0) -> Dictionary:
	var normalized_side := side.strip_edges().to_lower()
	if (
		_pending_wall_boost_frames <= 0.0
		or _pending_wall_boost_side == ""
		or normalized_side != _pending_wall_boost_side
	):
		return {}
	_pending_wall_boost_side = ""
	_pending_wall_boost_frames = 0.0
	_clear_wallward_curve()
	var source_speed := pre_wall_speed if pre_wall_speed >= 0.0 else ball_vel.length()
	var pre_hit_speed := _pending_pre_hit_speed if _pending_pre_hit_speed > 0.001 else source_speed
	_pending_pre_hit_speed = 0.0
	_boss_guard_restore_effective_speed = pre_hit_speed * maxf(1.0, impact_boost)
	var boosted_speed := source_speed * _wall_rebound_mult
	var away_from_wall_sign := 1.0 if normalized_side == "left" else -1.0
	var boosted_velocity := Vector2(
		away_from_wall_sign,
		-_pending_wall_upward_ratio
	).normalized() * boosted_speed
	_pending_wall_upward_ratio = WALL_REBOUND_UPWARD_RATIO_MIN
	open_boosted_ball_speed_cap(boosted_velocity.length())
	return {
		"ball_vel": boosted_velocity,
		"wall_bank_shot_rebound_boosted": true,
	}


func consume_boss_guard_wall_speed_restore_effective_speed() -> float:
	var restore_speed := maxf(0.0, _boss_guard_restore_effective_speed)
	if restore_speed <= 0.001:
		return 0.0
	_boss_guard_restore_effective_speed = 0.0
	_boosted_ball_speed_cap = 0.0
	_boosted_ball_speed_cap_frames = 0.0
	return restore_speed


func advance_ball_motion_modifiers(fps_scale: float) -> void:
	var safe_scale := maxf(0.0, fps_scale)
	if _pending_wall_boost_frames > 0.0:
		_pending_wall_boost_frames = maxf(0.0, _pending_wall_boost_frames - safe_scale)
		if _pending_wall_boost_frames <= 0.0:
			_pending_wall_boost_side = ""
			_pending_wall_upward_ratio = WALL_REBOUND_UPWARD_RATIO_MIN
			_pending_pre_hit_speed = 0.0
			_clear_wallward_curve()
	if _boosted_ball_speed_cap_frames > 0.0:
		_boosted_ball_speed_cap_frames = maxf(0.0, _boosted_ball_speed_cap_frames - safe_scale)
		if _boosted_ball_speed_cap_frames <= 0.0:
			_boosted_ball_speed_cap = 0.0
			_boss_guard_restore_effective_speed = 0.0


func get_boosted_ball_speed_cap() -> float:
	if _boosted_ball_speed_cap_frames <= 0.0:
		return 0.0
	return maxf(0.0, _boosted_ball_speed_cap)


func open_boosted_ball_speed_cap(speed: float) -> void:
	_boosted_ball_speed_cap = maxf(_boosted_ball_speed_cap, maxf(0.0, speed))
	_boosted_ball_speed_cap_frames = BOOSTED_BALL_SPEED_CAP_FRAMES


func is_pending() -> bool:
	return _pending_wall_boost_side != "" and _pending_wall_boost_frames > 0.0


func get_pending_wall_side() -> String:
	return _pending_wall_boost_side if is_pending() else ""


# 벽 도달 전 소유가 끝날 때(보스 가드·플레이어 재타격) 커브와 벽 가속만 접는다. 복원 속도·캡 창은 유지.
func clear_pending() -> void:
	_pending_wall_boost_side = ""
	_pending_wall_boost_frames = 0.0
	_pending_wall_upward_ratio = WALL_REBOUND_UPWARD_RATIO_MIN
	_pending_pre_hit_speed = 0.0
	_base_direction = Vector2.ZERO
	_curve_strength = 1.0
	_wall_rebound_mult = WALL_REBOUND_SPEED_MULT
	_clear_wallward_curve()


func clear() -> void:
	clear_pending()
	_boosted_ball_speed_cap = 0.0
	_boosted_ball_speed_cap_frames = 0.0
	_boss_guard_restore_effective_speed = 0.0


func get_snapshot() -> Dictionary:
	return {
		"pending_wall_boost_side": _pending_wall_boost_side,
		"pending_wall_boost_frames": _pending_wall_boost_frames,
		"pending_wall_upward_ratio": _pending_wall_upward_ratio,
		"pending_pre_hit_speed": _pending_pre_hit_speed,
		"wall_curve_vertical_sign": _wall_curve_vertical_sign,
		"curve_strength": _curve_strength,
		"wall_rebound_mult": _wall_rebound_mult,
		"base_direction": _base_direction,
		"wall_curve_elapsed_frames": _wall_curve_elapsed_frames,
		"wall_curve_duration_frames": _wall_curve_duration_frames,
		"boosted_ball_speed_cap": get_boosted_ball_speed_cap(),
		"boss_guard_restore_effective_speed": _boss_guard_restore_effective_speed,
	}


# 직선 기준 방향과 순수 커브 사이를 강도로 섞는다. 기준 방향이 없거나 강도 1 이면 연환팽이 커브 그대로.
func blended_direction(side: String, progress: float) -> Vector2:
	var full := curve_direction(side, progress)
	if _curve_strength >= 1.0 or _base_direction.length_squared() <= 0.0001:
		return full
	if _curve_strength <= 0.0:
		return _base_direction
	return _base_direction.slerp(full, _curve_strength).normalized()


func curve_direction(side: String, progress: float) -> Vector2:
	var side_sign := -1.0 if side == "left" else 1.0
	var vertical_ratio := (
		_wall_curve_vertical_sign
		* cos(clampf(progress, 0.0, 1.0) * PI)
		* WALLWARD_CURVE_VERTICAL_RATIO
	)
	return Vector2(side_sign, vertical_ratio).normalized()


func _clear_wallward_curve() -> void:
	_wall_curve_vertical_sign = 1.0
	_wall_curve_elapsed_frames = 0.0
	_wall_curve_duration_frames = WALLWARD_CURVE_MIN_FRAMES

extends RefCounted

# 즉살 후보 판정(2026-10-05, 사용자 "보스가 공을 바로앞에 두고있을 때 회천비륜 … 선풍각으로 공을 맞췄을 때 공이 보스 뒤로
# 넘어가면서 보스가 패배 … '즉살!' 이라는 연출이 뜨게" → "이런 득점이 나올때마다 띄우는걸로").
#
# 왜 이 두 스킬만인가: 보스는 공을 친 뒤 10 프레임 동안 다시 공에 닿지 않는다(paddle_bounce_boss_post_hit_handler
# BOSS_COLLISION_COOLDOWN_FRAMES, 원작 파리티). 그 사이 보스 코앞의 공에 닿을 수 있는 건 날아가 공을 쫓는 회천비륜 방패와
# 공 옆으로 순간이동해 차는 선풍각뿐이고, 그 틈에 보스 쪽으로 친 공은 보스 몸을 그대로 지나 득점이 된다.
#
# 판정(스킬이 공을 친 그 순간, 한 번):
#   1. 친 뒤 공이 위(보스 쪽)로 간다.
#   2. 공이 보스 바로 앞이다: 공 중심이 보스 히트박스에 닿기 시작하는 높이에서 FRONT_DEPTH 안쪽이고, 이미 보스 뒤로
#      넘어간 공(보스와 위 벽 사이)은 아니다.
#   3. 공의 직선 경로가 보스 히트박스(충돌 판정과 같은 패딩·난쟁이마술 축소)를 지난다.
# 통과하면 ball_intensity 에 후보를 남기고, 아니면 이전 후보를 지운다(같은 공을 다른 스킬이 다시 친 것이다).
# 보스가 실제로 막았는지는 여기서 정하지 않는다: 막았으면 보스 접촉이 등록되고(contact_count 증가) 득점 초크 포인트의
# peek 이 후보를 버린다. 보스를 지나 득점까지 간 공만 "즉살"이 된다.
#
# 표시 전용 규칙이다: 공 속도·판정·점수·전역 RNG 를 건드리지 않는다.

const SOURCE_SHIELD_KITING := "shield_kiting"
const SOURCE_SHADOW_STEP := "shadow_step"

# 공 중심이 보스 히트박스 아래 접촉선(패딩 + 공 반지름)에서 이만큼 아래까지가 "바로 앞"이다.
# 보스 재충돌 잠금 10 프레임 동안 공이 되돌아올 수 있는 거리(공속 10~16 px/f)를 덮는다.
const FRONT_DEPTH := 160.0
const DEFAULT_BALL_SIZE := 28.6
const DEFAULT_HITBOX_PADDING := 5.0
const DEFAULT_BOSS_SIZE := Vector2(100.0, 40.0)
const MIN_UPWARD_SPEED := 0.5


static func is_known_source(source: String) -> bool:
	return source == SOURCE_SHIELD_KITING or source == SOURCE_SHADOW_STEP


# 볼 충돌 판정(ball_motion_collision_detector)과 같은 보스 사각형. 공 경로 컨텍스트(boss_paddle_size)와
# 플레이어 조작 설정(boss_paddle_width / boss_hitbox_height) 둘 다 읽는다. 보스 위치가 없으면 빈 사각형.
static func resolve_boss_rect(context: Dictionary) -> Rect2:
	var boss_value: Variant = context.get("boss_pos", null)
	if not (boss_value is Vector2):
		return Rect2()
	var boss_pos: Vector2 = boss_value
	var size: Vector2 = DEFAULT_BOSS_SIZE
	var size_value: Variant = context.get("boss_paddle_size", null)
	if size_value is Vector2:
		size = size_value
	else:
		size = Vector2(
			float(context.get("boss_paddle_width", DEFAULT_BOSS_SIZE.x)),
			float(context.get("boss_hitbox_height", DEFAULT_BOSS_SIZE.y))
		)
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	var shrink: float = clampf(float(context.get("boss_collision_shrink_scale", 1.0)), 0.05, 1.0)
	var padding: float = maxf(0.0, float(context.get("hitbox_padding", DEFAULT_HITBOX_PADDING)))
	var center_x: float = boss_pos.x + size.x * 0.5
	var effective_width: float = size.x * shrink
	return Rect2(
		center_x - effective_width * 0.5 - padding,
		boss_pos.y - padding,
		effective_width + padding * 2.0,
		size.y + padding * 2.0
	)


static func is_point_blank_through_boss(ball_center: Vector2, next_vel: Vector2, ball_size: float, boss_rect: Rect2) -> bool:
	if boss_rect.size.x <= 0.0 or boss_rect.size.y <= 0.0:
		return false
	if next_vel.y > -MIN_UPWARD_SPEED:
		return false
	var radius: float = maxf(1.0, ball_size) * 0.5
	# 공 사각형이 보스 사각형과 겹치는 공 중심 높이 띠.
	var band_top: float = boss_rect.position.y - radius
	var band_bottom: float = boss_rect.end.y + radius
	if ball_center.y < band_top:
		return false
	if ball_center.y > band_bottom + FRONT_DEPTH:
		return false
	var rise: float = -next_vel.y
	var t_enter: float = maxf(0.0, (ball_center.y - band_bottom) / rise)
	var t_exit: float = (ball_center.y - band_top) / rise
	var x_enter: float = ball_center.x + next_vel.x * t_enter
	var x_exit: float = ball_center.x + next_vel.x * t_exit
	var low: float = minf(x_enter, x_exit)
	var high: float = maxf(x_enter, x_exit)
	return high >= boss_rect.position.x - radius and low <= boss_rect.end.x + radius


# 두 스킬의 공 타격 지점이 공 속도를 정한 직후 한 번 부른다. 반환 = 후보를 남겼는가.
static func record_skill_hit(
	deps: Dictionary,
	source: String,
	ball_center: Vector2,
	next_vel: Vector2,
	context: Dictionary
) -> bool:
	var intensity: Object = resolve_ball_intensity(deps)
	if intensity == null or not intensity.has_method("mark_instant_kill_candidate"):
		return false
	var ball_size: float = float(context.get("ball_size", DEFAULT_BALL_SIZE))
	if is_known_source(source) and is_point_blank_through_boss(ball_center, next_vel, ball_size, resolve_boss_rect(context)):
		intensity.mark_instant_kill_candidate(source, ball_center, next_vel)
		return true
	if intensity.has_method("clear_instant_kill_candidate"):
		intensity.clear_instant_kill_candidate()
	return false


# 공 경로 deps 는 ball_intensity 를 싣는다. 플레이어 조작 경로(선풍각 유도 타격)는 레지스트리에서 peek 한다
# (만들지 않는다: 공이 있는 전투면 이미 있다).
static func resolve_ball_intensity(deps: Dictionary) -> Object:
	var direct: Variant = deps.get("ball_intensity", null)
	if direct is Object and is_instance_valid(direct):
		return direct as Object
	var registry: Variant = deps.get("registry", null)
	if registry is Object and is_instance_valid(registry) and (registry as Object).has_method("get_cached_instance"):
		var cached: Variant = (registry as Object).call("get_cached_instance", "ball_intensity")
		if cached is Object and is_instance_valid(cached):
			return cached as Object
	return null

extends RefCounted

# 즉살 판정(2026-10-05). 사용자 "보스가 공을 바로앞에 두고있을 때 … 공이 보스 뒤로 넘어가면서 보스가 패배 … '즉살!'" →
# "이런 득점이 나올때마다" → "지맥진동의 바위가 보스앞에있을때 보스가 공을 바위에 때렸을때 공이 뒤로 튕겨나가면서 즉살이되더라고.
# 이와같이 즉살은 여러경우에서 발동이되는데 … 즉살자체를 고유기 느낌으로".
#
# 즉살은 친 기술이 아니라 일어난 일로 판정한다: 공이 보스를 뚫고 지나간 득점.
# 보스는 공을 친 뒤 10 프레임 동안 다시 공에 닿지 않는다(paddle_bounce_boss_post_hit_handler BOSS_COLLISION_COOLDOWN_FRAMES,
# 원작 파리티). 그 틈에 무엇이든(회천비륜 방패, 선풍각, 지맥진동 바위, 공중의 패들 …) 공을 보스 쪽으로 되돌리면, 위로 가는 공이
# 보스 히트박스와 겹친 채 그대로 지나간다. 공 움직임 스텝(ball_motion_stepper)이 보스 충돌 판정 바로 앞에서 그 겹침을 보고
# (is_piercing_boss) 스텝 컨텍스트에 관통 자리를 남기고, 움직임 처리기(ball_motion_event_processor)가 record_boss_pierce 로
# ball_intensity 에 후보를 남긴다. 그 뒤 접촉 없이 플레이어 득점이 나면 득점 초크 포인트가 즉살 연출을 건다.
#
# 표시 전용: 공 속도·판정·점수·전역 RNG 를 건드리지 않는다. 보스 사각형은 충돌 판정(ball_motion_collision_detector)과 같은
# 컨텍스트 키로 만든다. 보스가 아예 없는 상태(두더지왕 굴 복귀: boss_collision_blocked)는 관통이 아니다.

const SOURCE_BOSS_PIERCE := "boss_pierce"

const DEFAULT_BALL_SIZE := 28.6
const DEFAULT_HITBOX_PADDING := 5.0
const DEFAULT_BOSS_SIZE := Vector2(100.0, 40.0)


# 볼 충돌 판정과 같은 보스 사각형. 공 경로 컨텍스트(boss_paddle_size)와 플레이어 조작 설정(boss_paddle_width /
# boss_hitbox_height) 둘 다 읽는다. 보스 위치가 없으면 빈 사각형.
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


# 보스 재충돌 잠금 중 위로 가는 공이 보스 사각형과 겹친다 = 보스가 막지 못하고 공이 몸을 지나가는 중이다.
# 핫패스(공 서브스텝마다): 잠금이 없으면 비교 두 번으로 끝난다.
static func is_piercing_boss(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> bool:
	if ball_vel.y >= 0.0 or float(context.get("boss_collision_cooldown", 0.0)) <= 0.0:
		return false
	if bool(context.get("boss_collision_blocked", false)):
		return false
	var boss_rect: Rect2 = resolve_boss_rect(context)
	if boss_rect.size.x <= 0.0 or boss_rect.size.y <= 0.0:
		return false
	var size: float = maxf(1.0, ball_size)
	return boss_rect.intersects(Rect2(ball_pos.x - size * 0.5, ball_pos.y - size * 0.5, size, size))


# 움직임 처리기가 관통을 본 프레임에 한 번 부른다. 같은 관통(살아 있는 후보)은 처음 들어간 자리를 지킨다. 반환 = 새로 남겼는가.
static func record_boss_pierce(deps: Dictionary, pierce_pos: Vector2, ball_vel: Vector2) -> bool:
	var intensity: Object = resolve_ball_intensity(deps)
	if intensity == null or not intensity.has_method("mark_instant_kill_candidate"):
		return false
	if intensity.has_method("peek_instant_kill_candidate") and not Dictionary(intensity.peek_instant_kill_candidate()).is_empty():
		return false
	intensity.mark_instant_kill_candidate(SOURCE_BOSS_PIERCE, pierce_pos, ball_vel)
	return true


static func is_known_source(source: String) -> bool:
	return source == SOURCE_BOSS_PIERCE


# 공 경로 deps 는 ball_intensity 를 싣는다. 없으면 레지스트리에서 peek 한다(만들지 않는다: 공이 있는 전투면 이미 있다).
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

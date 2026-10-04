extends RefCounted

const HudObstacleBounce := preload("res://scripts/hud/hud_obstacle_bounce.gd")
const BASE_ROAM_SPEED := 0.6
const INITIAL_ROAM_SPEED := 0.4
const SIDE_MARGIN := 40.0
const BOTTOM_MARGIN := 100.0
const TOP_MARGIN := 70.0
const LAUNCH_SPEED := 13.0
const LAUNCH_DECAY := 0.94
const LAUNCH_SPEED_BOOST := 3.0
const LAUNCH_BOOST_FRAMES := 34.0
# 피드백28 A1(2026-09-17): 팽이 몸통 반경(skill state 의 TOP_RADIUS 와 같음). 와이드 전장의 HUD 장애물(보스 스킬카드·
# 액티브 아이템 트레이·구슬)은 벽과 같은 판정이라 팽이가 그 안에 들어가 머물지 않고 튕겨 나온다.
const HUD_BOUNCE_RADIUS := 20.0


static func apply_launch(top: Dictionary, index: int, vertical_sign: float = 1.0) -> void:
	var direction := launch_direction(index, vertical_sign)
	top["launched"] = true
	top["whip_phase"] = "spinning"
	top["rotation_speed"] = 20.0
	top["vx"] = direction.x * LAUNCH_SPEED
	top["vy"] = direction.y * LAUNCH_SPEED
	top["speed_boost"] = LAUNCH_SPEED_BOOST
	top["boost_timer"] = LAUNCH_BOOST_FRAMES
	top["launch_boost"] = true
	top["zigzag_timer"] = 0.0


static func launch_direction(index: int, vertical_sign: float = 1.0) -> Vector2:
	# Dalji's first top takes a clean shallow skid; later tops alternate between
	# shallow and diagonal launches. Player-owned tops mirror only the vertical
	# sign so their launch silhouette and decay stay identical to the boss skill.
	var side := -1.0 if index % 2 == 0 else 1.0
	var angle_deg: float
	if index == 0:
		angle_deg = randf_range(18.0, 30.0)
	elif randf() < 0.6:
		angle_deg = randf_range(16.0, 32.0)
	else:
		angle_deg = randf_range(34.0, 48.0)
	var angle := deg_to_rad(angle_deg)
	return Vector2(side * cos(angle), signf(vertical_sign) * sin(angle))


static func update_running_top(
	top: Dictionary,
	fps_scale: float,
	width: float,
	height: float,
	vertical_sign: float = 1.0,
	keep_in_field: bool = false
) -> void:
	var direction_sign := signf(vertical_sign)
	if is_zero_approx(direction_sign):
		direction_sign = 1.0
	var boost_timer := float(top.get("boost_timer", 0.0))
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - fps_scale)
		top["boost_timer"] = boost_timer
		if bool(top.get("launch_boost", false)):
			# 팽이마다 감쇠를 덮어쓸 수 있다(분노 달지의 멀리 미끄러지는 발사, 2026-10-05). 없으면 기본 감쇠.
			var decay := pow(float(top.get("launch_decay", LAUNCH_DECAY)), fps_scale)
			top["vx"] = float(top.get("vx", 0.0)) * decay
			top["vy"] = float(top.get("vy", 0.0)) * decay
		if boost_timer <= 0.0:
			top["speed_boost"] = 0.0
			top["launch_boost"] = false
			top["vx"] = float(top.get("vx", 0.0)) * 0.25
			top["vy"] = BASE_ROAM_SPEED * direction_sign

	top["rotation"] = float(top.get("rotation", 0.0)) + float(top.get("rotation_speed", 20.0)) * fps_scale
	top["zigzag_timer"] = float(top.get("zigzag_timer", 0.0)) + fps_scale

	if float(top.get("boost_timer", 0.0)) <= 0.0:
		var zigzag_timer := int(top.get("zigzag_timer", 0.0))
		var period := randi_range(20, 40)
		if period > 0 and zigzag_timer % period == 0:
			top["vx"] = randf_range(-2.0, 2.0)
		var wave_x := sin(float(top.get("zigzag_timer", 0.0)) * 0.1) * 0.5
		top["x"] = float(top.get("x", 0.0)) + (float(top.get("vx", 0.0)) + wave_x) * fps_scale
		top["y"] = float(top.get("y", 0.0)) + float(top.get("vy", INITIAL_ROAM_SPEED * direction_sign)) * fps_scale
	else:
		top["x"] = float(top.get("x", 0.0)) + float(top.get("vx", 0.0)) * fps_scale
		top["y"] = float(top.get("y", 0.0)) + float(top.get("vy", 0.0)) * fps_scale

	if float(top.get("x", 0.0)) < SIDE_MARGIN or float(top.get("x", 0.0)) > width - SIDE_MARGIN:
		top["vx"] = -float(top.get("vx", 0.0))
		top["x"] = clampf(float(top.get("x", 0.0)), SIDE_MARGIN, width - SIDE_MARGIN)

	if keep_in_field:
		var min_y := TOP_MARGIN
		var max_y := maxf(min_y, height - BOTTOM_MARGIN)
		if float(top.get("y", 0.0)) < min_y or float(top.get("y", 0.0)) > max_y:
			top["vy"] = -float(top.get("vy", BASE_ROAM_SPEED * direction_sign))
			top["y"] = clampf(float(top.get("y", 0.0)), min_y, max_y)
	elif float(top.get("y", 0.0)) < height - BOTTOM_MARGIN and float(top.get("boost_timer", 0.0)) <= 0.0:
		# Preserve the shipped boss behavior exactly: once the launch skid ends,
		# Dalji's top resumes its slow downward drift.
		top["vy"] = BASE_ROAM_SPEED


# 피드백28 A1: HUD 장애물(사각·원)을 벽처럼 취급한다. 팽이 원이 장애물과 겹치면 가장 얕은 축으로 밀어내고 그 축의 속도를
# 뒤집는다(그 축으로 들어가는 중일 때만). 공에 맞아 밀린 팽이가 스킬카드 HUD 나 아이템 트레이 안으로 들어가 머무르던 것을
# 막는다. 760 레거시는 장애물 목록이 비어 있어 무변. 반환 = 튕긴 장애물 id("" 이면 없음).
static func bounce_off_hud_obstacles(top: Dictionary, obstacles: Array, radius: float = HUD_BOUNCE_RADIUS) -> String:
	# 기하는 공용 HudObstacleBounce(피드백28 B2/B3 와 공유). 완전 반사(restitution 1).
	var hit: Dictionary = HudObstacleBounce.reflect(
		Vector2(float(top.get("x", 0.0)), float(top.get("y", 0.0))),
		Vector2(float(top.get("vx", 0.0)), float(top.get("vy", 0.0))),
		radius, obstacles, 1.0)
	var obstacle_id := str(hit.obstacle_id)
	if obstacle_id.is_empty():
		return ""
	var pos: Vector2 = hit.pos
	var vel: Vector2 = hit.vel
	top["x"] = pos.x
	top["y"] = pos.y
	top["vx"] = vel.x
	top["vy"] = vel.y
	return obstacle_id

extends RefCounted

const HudObstacleBounce := preload("res://scripts/hud/hud_obstacle_bounce.gd")

# 피드백28 B2(2026-09-17): 무혼 드랍이 기력구슬·활주구슬·초식구슬(HUD 장애물)에 닿으면 통통 튕기며(감쇠 반사) 아래로
# 떨어진다. 옛 코드는 전장 좌우 벽만 알아 구슬 뒤로 들어가(패들이 못 닿는 자리) 사라졌다. 장애물 목록이 비면(760) 무변.
const HUD_BOUNCE_RESTITUTION := 0.55
# 2026-09-25 실플레이 "무혼이 떨어지다가 초식구슬에 걸림": 왼쪽 벽과 첫 초식구슬 틈(스매셔 17px·세린 10px)과 초식구슬
# 사이 틈(18.5px)이 무혼 지름(24px)보다 좁아, 순수 반사로는 V자 홈이 안정 평형이 되어 수명(600)이 다할 때까지 멈췄다.
# 홈을 비집고 빠지면 패들이 못 닿는 구석(기력구슬 뒤)으로 떨어졌다. HUD 장애물은 무혼을 전장 쪽으로만 흘려보낸다:
# 닿을 때마다 전장 쪽 가로 속도를 최소 SHED_X 로, 밑면이 아닌 접촉(법선 y < POP_MAX_NORMAL_Y)은 위로 최소 POP_Y 로
# 튕겨 멈추지 않고 통통 튀며 구슬 줄을 넘어간다. 누적 접촉이 TRAPPED 프레임을 넘으면(장애물 안에서 생긴 드랍 등)
# 장애물을 무시하고 전장 쪽으로 떠 흘러 빠져나온 뒤 다시 떨어진다.
const HUD_SHED_MIN_SPEED_X := 2.5
const HUD_SHED_MIN_POP_Y := 4.0
const HUD_SHED_POP_MAX_NORMAL_Y := 0.7
const HUD_TRAPPED_CONTACT_FRAMES := 90.0
const HUD_ESCAPE_SPEED_X := 3.0


static func update_drop(
	drop: Dictionary,
	fps_scale: float,
	play_left: float,
	play_right: float,
	play_height: float,
	default_size: float,
	max_fall_speed: float,
	acceleration: float,
	bounce_damping: float,
	hud_obstacles: Array = []
) -> bool:
	drop["life"] = float(drop.get("life", 0.0)) - fps_scale
	if float(drop.get("life", 0.0)) <= 0.0:
		return false

	var pos: Vector2 = _get_vector2(drop.get("pos", Vector2.ZERO), Vector2.ZERO)
	var vel: Vector2 = _get_vector2(drop.get("vel", Vector2.ZERO), Vector2.ZERO)
	var size: float = max(1.0, float(drop.get("size", default_size)))
	var float_timer: float = float(drop.get("float_timer", 0.0)) + 0.05 * fps_scale
	var escaping := not hud_obstacles.is_empty() and bool(drop.get("hud_escape", false))
	pos.x += (vel.x + sin(float_timer) * 0.1) * fps_scale
	pos.y += vel.y * fps_scale
	if not escaping:
		vel.y = min(max_fall_speed, vel.y + acceleration * fps_scale)

	if pos.x <= play_left + size:
		pos.x = play_left + size
		vel.x = abs(vel.x) * bounce_damping
	elif pos.x >= play_right - size:
		pos.x = play_right - size
		vel.x = -abs(vel.x) * bounce_damping
	vel.x *= pow(0.98, fps_scale)
	if not hud_obstacles.is_empty():
		var arena_dir := 1.0 if pos.x < (play_left + play_right) * 0.5 else -1.0
		var hit: Dictionary = HudObstacleBounce.reflect(pos, vel, size, hud_obstacles, HUD_BOUNCE_RESTITUTION)
		var touching := not str(hit.obstacle_id).is_empty()
		if escaping:
			if touching:
				vel = Vector2(arena_dir * HUD_ESCAPE_SPEED_X, 0.0)
			else:
				drop.erase("hud_escape")
		elif touching:
			pos = hit.pos
			vel = hit.vel
			vel.x = arena_dir * maxf(vel.x * arena_dir, HUD_SHED_MIN_SPEED_X)
			var normal: Vector2 = hit.normal
			if normal.y < HUD_SHED_POP_MAX_NORMAL_Y:
				vel.y = minf(vel.y, -HUD_SHED_MIN_POP_Y)
			# 밀어내기가 벽 너머로 내보내면 다음 프레임 벽 클램프가 다시 구슬 속으로 넣어 홈을 비집고 빠진다.
			pos.x = clampf(pos.x, play_left + size, play_right - size)
			drop["hud_bounce_id"] = str(hit.obstacle_id)
			var contact := float(drop.get("hud_contact_time", 0.0)) + fps_scale
			if contact >= HUD_TRAPPED_CONTACT_FRAMES:
				contact = 0.0
				drop["hud_escape"] = true
				vel = Vector2(arena_dir * HUD_ESCAPE_SPEED_X, 0.0)
			drop["hud_contact_time"] = contact
	elif drop.has("hud_escape"):
		drop.erase("hud_escape")
	if pos.y > play_height - size:
		return false

	drop["pos"] = pos
	drop["vel"] = vel
	drop["float_timer"] = float_timer
	drop["rotation"] = float(drop.get("rotation", 0.0)) + float(drop.get("rotation_speed", 0.07)) * fps_scale
	var glow_timer: float = float(drop.get("glow_timer", 0.0)) + 0.1 * fps_scale
	drop["glow_timer"] = glow_timer
	drop["glow_intensity"] = 0.7 + 0.3 * abs(sin(glow_timer))
	return true


static func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

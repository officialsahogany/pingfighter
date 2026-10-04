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
# 2026-10-05 사용자 "벼락방패 활성화중에 무혼이 벼락방패 방패 위로 떨어지면 방패에 닿아서 물리적으로 튕겨나가게해줘
# ( 벼리가 벼락방패를 비활성화하고 무혼을 획득할 수 있도록)": 벼리가 든 벼락방패 판에 닿은 무혼은 판 면의 법선으로
# 밀려나며 들어오는 속도만 감쇠 반사돼 통통 튀고, 판 밑 패들에 닿지 않는다. 판은 그림대로 가운데가 두껍고 양끝이
# 뾰족한 렌즈라(half_thickness_profile) 무혼은 볼록한 윗면을 타고 끝으로 굴러떨어진다. 먹으려면 닿기 전에 방패를
# 내린다. 판은 소유자 갱신마다 한 번 resolve_shield_plate 로 받는다.
const SHIELD_BOUNCE_RESTITUTION := 0.55


## 벼리's raised 벼락방패 plate for the drop loop ({center, axis_right, half_size,
## half_thickness_profile}), or {} when no shield guard is up. Owners resolve it once per
## update, outside the per-drop loop.
static func resolve_shield_plate(context: Dictionary, deps: Dictionary) -> Dictionary:
	var shield: Object = deps.get("blacksmith_thor_shield_state", null)
	if shield == null or not shield.has_method("get_pickup_plate_box"):
		return {}
	var plate: Variant = shield.get_pickup_plate_box(context)
	return plate if plate is Dictionary else {}


## Face of a plate at `along` (px from its centre along its long axis) as Vector2(half
## thickness, slope of that thickness per px along). Without a profile it is a flat slab of
## half_size.y.
static func plate_face_at(plate: Dictionary, along: float) -> Vector2:
	var half: Vector2 = _get_vector2(plate.get("half_size", Vector2.ZERO), Vector2.ZERO)
	var profile_value: Variant = plate.get("half_thickness_profile", null)
	if not profile_value is PackedFloat32Array or half.x <= 0.0:
		return Vector2(half.y, 0.0)
	var profile: PackedFloat32Array = profile_value
	if profile.size() < 2:
		return Vector2(half.y, 0.0)
	var step: float = 2.0 * half.x / float(profile.size() - 1)
	var t: float = clampf((along + half.x) / step, 0.0, float(profile.size() - 1))
	var index: int = mini(int(t), profile.size() - 2)
	return Vector2(lerpf(profile[index], profile[index + 1], t - float(index)), (profile[index + 1] - profile[index]) / step)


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
	hud_obstacles: Array = [],
	shield_plate: Dictionary = {}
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
	if not shield_plate.is_empty():
		# Plate frame: along its long axis and across it (+ = toward her hands).
		var axis: Vector2 = _get_vector2(shield_plate.get("axis_right", Vector2.RIGHT), Vector2.RIGHT)
		var across_axis := Vector2(-axis.y, axis.x)
		var half: Vector2 = _get_vector2(shield_plate.get("half_size", Vector2.ZERO), Vector2.ZERO)
		var rel: Vector2 = pos - _get_vector2(shield_plate.get("center", Vector2.ZERO), Vector2.ZERO)
		var along: float = rel.dot(axis)
		var across: float = rel.dot(across_axis)
		if absf(along) <= half.x and absf(across) < half.y + size:
			# Meet the face on the drop's side, sloped like the drawn lens, so a drop near a tip
			# rolls off it; a drop the plate swept over leaves through that face too.
			var face_at: Vector2 = plate_face_at(shield_plate, along)
			var face: float = -1.0 if across < 0.0 else 1.0
			var face_normal := Vector2(-face_at.y, face).normalized()
			var gap: float = (face * across - face_at.x) * absf(face_normal.y)
			if gap < size:
				var normal: Vector2 = axis * face_normal.x + across_axis * face_normal.y
				pos += normal * (size - gap)
				var into: float = vel.dot(normal)
				if into < 0.0:
					vel -= (1.0 + SHIELD_BOUNCE_RESTITUTION) * into * normal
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

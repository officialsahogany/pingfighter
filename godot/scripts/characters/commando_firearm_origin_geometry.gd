extends RefCounted

const CommandoFirearmProjectileSpawnState := preload("res://scripts/characters/commando_firearm_projectile_spawn_state.gd")
const CommandoAimAnchorTable := preload("res://scripts/characters/commando_aim_anchor_table.gd")


static func get_player_muzzle_pos(config: Dictionary, field_size: Vector2) -> Vector2:
	var player_pos: Vector2 = get_player_pos_from_config(config, field_size)
	var paddle_width: float = get_player_paddle_width_from_config(config)
	var paddle_height: float = get_player_paddle_height_from_config(config)
	return Vector2(
		player_pos.x + paddle_width * 0.5,
		player_pos.y + min(paddle_height * 0.34, 18.0)
	)


static func get_commando_fire_sheet_world_pos(
	config: Dictionary,
	source_pos: Vector2,
	field_size: Vector2,
	source_cell_size: Vector2,
	player_foot_y_offset: float
) -> Vector2:
	var player_pos: Vector2 = get_player_pos_from_config(config, field_size)
	var paddle_width: float = get_player_paddle_width_from_config(config)
	var paddle_height: float = get_player_paddle_height_from_config(config)
	var paddle_scale: float = get_player_paddle_scale_from_config(config, paddle_width)
	var draw_size: Vector2 = source_cell_size * paddle_scale
	var visual_top_left := Vector2(
		player_pos.x + paddle_width * 0.5 - draw_size.x * 0.5,
		player_pos.y + paddle_height - draw_size.y + player_foot_y_offset
	)
	return visual_top_left + source_pos * paddle_scale


static func get_player_pos_from_config(config: Dictionary, field_size: Vector2) -> Vector2:
	var fallback := Vector2(field_size.x * 0.5, field_size.y - 70.0)
	return get_vector2(config.get("player_pos", fallback), fallback)


static func get_player_paddle_width_from_config(config: Dictionary) -> float:
	return max(1.0, float(config.get("paddle_width", config.get("player_paddle_width", 155.0))))


static func get_player_paddle_height_from_config(config: Dictionary) -> float:
	return max(1.0, float(config.get("paddle_height", config.get("player_paddle_height", 50.0))))


static func get_player_paddle_scale_from_config(config: Dictionary, paddle_width: float) -> float:
	return max(0.1, float(config.get("player_paddle_scale", max(1.0, paddle_width / 155.0))))


static func get_boss_target_pos(config: Dictionary, field_width: float) -> Vector2:
	var fallback := Vector2(field_width * 0.5 - 50.0, 60.0)
	var boss_pos: Vector2 = get_vector2(config.get("boss_pos", fallback), fallback)
	var boss_width: float = max(1.0, float(config.get("boss_paddle_width", 100.0)))
	var boss_height: float = max(1.0, float(config.get("boss_hitbox_height", 40.0)))
	return Vector2(
		boss_pos.x + boss_width * 0.5,
		boss_pos.y + boss_height * 0.5
	)


static func get_firearm_origin(
	weapon_id: String,
	config: Dictionary,
	profile: Dictionary,
	field_size: Vector2,
	source_cell_size: Vector2,
	player_foot_y_offset: float,
	pistol_muzzle_source: Vector2,
	bazooka_muzzle_source: Vector2,
	net_gun_muzzle_source: Vector2,
	base_weapon_id: String
) -> Vector2:
	if is_pistol_weapon(weapon_id, base_weapon_id) and not bool(profile.get("slingshot", false)):
		return get_commando_fire_sheet_world_pos(
			config,
			pistol_muzzle_source,
			field_size,
			source_cell_size,
			player_foot_y_offset
		)
	if bool(profile.get("vertical_launch", false)):
		return get_commando_fire_sheet_world_pos(
			config,
			bazooka_muzzle_source,
			field_size,
			source_cell_size,
			player_foot_y_offset
		)
	if weapon_id == "net_gun":
		return get_commando_fire_sheet_world_pos(
			config,
			net_gun_muzzle_source,
			field_size,
			source_cell_size,
			player_foot_y_offset
		)
	return get_player_muzzle_pos(config, field_size)


static func get_firearm_aim_origin(_weapon_id: String, origin: Vector2) -> Vector2:
	return origin


static func build_firearm_spawn_geometry_state(
	weapon_id: String,
	config: Dictionary,
	profile: Dictionary,
	field_size: Vector2,
	source_cell_size: Vector2,
	player_foot_y_offset: float,
	pistol_muzzle_source: Vector2,
	bazooka_muzzle_source: Vector2,
	net_gun_muzzle_source: Vector2,
	base_weapon_id: String
) -> Dictionary:
	var origin: Vector2 = get_firearm_origin(
		weapon_id,
		config,
		profile,
		field_size,
		source_cell_size,
		player_foot_y_offset,
		pistol_muzzle_source,
		bazooka_muzzle_source,
		net_gun_muzzle_source,
		base_weapon_id
	)
	var target: Vector2 = get_boss_target_pos(config, field_size.x)
	var aim_origin: Vector2 = get_firearm_aim_origin(weapon_id, origin)
	var angle_offset: float = float(profile.get("angle_offset", 0.0))
	var pointer_aim: Dictionary = get_pointer_aim(config, weapon_id, base_weapon_id, profile)
	if pointer_aim.is_empty() and bool(profile.get("vertical_launch", false)) and config.get("commando_aim_snapshot", null) is Dictionary:
		# 2026-09-23: 벽력완구 발사는 옛 발사 시트 대신 조준 자세 + 오버레이로 그린다. 발사 창 동안 몸은
		# 가운데 띠로 서서 완구를 곧게 세우므로 발사구도 그 오버레이 끝(가운데 띠·각 0)이다(표시=물리).
		var vertical_muzzle: Vector2 = CommandoAimAnchorTable.resolve_muzzle_source(CommandoAimAnchorTable.BAND_CENTER, weapon_id, 0.0)
		if source_cell_size != Vector2.ZERO:
			origin = get_commando_fire_sheet_world_pos(config, vertical_muzzle, field_size, source_cell_size, player_foot_y_offset)
			aim_origin = origin
	if not pointer_aim.is_empty():
		# 트윈스틱 조준(2026-09-22): 보스 자동 목표 대신 포인터 방향으로 쏜다. 총구는 조준
		# 스냅샷의 셀 좌표(무기 오버레이 회전 끝점)를 플레이어 시각 rect 로 사상한 자리.
		var muzzle_source: Vector2 = get_vector2(pointer_aim.get("muzzle_source", Vector2.ZERO), Vector2.ZERO)
		if muzzle_source != Vector2.ZERO and source_cell_size != Vector2.ZERO:
			origin = get_commando_fire_sheet_world_pos(config, muzzle_source, field_size, source_cell_size, player_foot_y_offset)
			aim_origin = origin
		var aim_direction: Vector2 = get_vector2(pointer_aim.get("direction", Vector2.UP), Vector2.UP)
		if str(profile.get("kind", "bullet")) == "support":
			# 화전 지원은 낙하 지점이 목표다: 포인터 자리(전장 안으로 클램프).
			var pointer: Vector2 = get_vector2(pointer_aim.get("pointer", target), target)
			target = Vector2(clampf(pointer.x, 0.0, field_size.x), clampf(pointer.y, 0.0, field_size.y))
		else:
			target = aim_origin + aim_direction * POINTER_AIM_TARGET_DISTANCE
	var direction: Vector2 = CommandoFirearmProjectileSpawnState.get_fire_direction(
		target,
		aim_origin,
		bool(profile.get("vertical_launch", false)),
		angle_offset
	)
	return {
		"origin": origin,
		"target": target,
		"aim_origin": aim_origin,
		"angle_offset": angle_offset,
		"direction": direction,
		"pointer_aimed": not pointer_aim.is_empty(),
	}


# 포인터 조준을 받는 화기(사용자 2026-09-22): 단총통·삼안속총·연주총통·투망총통·신기화전.
# 벽력완구(수직 발사)·질려포통·화조뢰는 종전 자동 조준.
const POINTER_AIM_WEAPON_IDS := {
	"pistol": true,
	"commando_pistol": true,
	"ak47": true,
	"net_gun": true,
	"fire_support": true,
}
const POINTER_AIM_TARGET_DISTANCE := 1600.0


static func is_pointer_aim_weapon(weapon_id: String, base_weapon_id: String) -> bool:
	return bool(POINTER_AIM_WEAPON_IDS.get(weapon_id, false)) or weapon_id == base_weapon_id


# config.commando_aim_snapshot 이 살아 있고(포인터 가용) 이 화기가 조준형이면 그 스냅샷, 아니면 {}.
static func get_pointer_aim(config: Dictionary, weapon_id: String, base_weapon_id: String, profile: Dictionary) -> Dictionary:
	if bool(profile.get("vertical_launch", false)) or bool(profile.get("slingshot", false)):
		return {}
	if not is_pointer_aim_weapon(weapon_id, base_weapon_id):
		return {}
	var snapshot: Variant = config.get("commando_aim_snapshot", null)
	if not (snapshot is Dictionary) or not bool((snapshot as Dictionary).get("available", false)):
		return {}
	return snapshot


static func is_pistol_weapon(weapon_id: String, base_weapon_id: String) -> bool:
	return weapon_id == base_weapon_id or weapon_id == "commando_pistol"


static func get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback

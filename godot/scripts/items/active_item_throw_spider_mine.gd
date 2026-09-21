extends RefCounted

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const HudObstacleFrameCache := preload("res://scripts/hud/hud_obstacle_frame_cache.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")


func throw_spider_mine(controller: Object, owner: Object, pending_throw: Dictionary, registry: Object) -> void:
	deploy_mine(controller, owner, _get_vector2(pending_throw, "start_position", Vector2.ZERO), registry)

	var audio: Object = _get_instance(registry, "game_audio")
	if audio != null and audio.has_method("play_throw"):
		audio.play_throw()


func deploy_mine(controller: Object, owner: Object, fallback_player_pos: Vector2 = Vector2.ZERO, registry: Object = null) -> void:
	var field_width: float = _get_float(controller, "field_width", 760.0)
	var field_height: float = _get_float(controller, "FIELD_HEIGHT", 750.0)
	var mine_size: float = _get_float(controller, "SPIDER_MINE_SIZE", 26.0)
	var player_pos_fallback: Vector2 = fallback_player_pos
	if player_pos_fallback == Vector2.ZERO:
		player_pos_fallback = Vector2(field_width * 0.5, field_height - 50.0)
	var player_pos: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "player_pos", player_pos_fallback)
	var player_width: float = max(1.0, float(BattleSceneOwnerReader.get_value(owner, "player_paddle_width", 155.0)))
	var player_height: float = 50.0
	var player_center := Vector2(player_pos.x + player_width * 0.5, player_pos.y + player_height * 0.5)
	var boss_width: float = max(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_paddle_width", 100.0)))
	var side: String = "left" if player_center.x <= field_width * 0.5 else "right"
	var floor_center_y: float = min(
		player_pos.y + player_height - mine_size * 0.5 + 2.0,
		field_height - mine_size * 0.5 - _get_float(controller, "SPIDER_MINE_FLOOR_CLEARANCE", 10.0)
	)
	var wall_inset: float = mine_size * 0.5 + _get_float(controller, "SPIDER_MINE_WALL_OFFSET", 18.0)
	var wall_center_x: float = wall_inset if side == "left" else field_width - wall_inset
	# 1334 전장에서는 옆벽 끝(x=31)까지 보스가 자폭 4초 안에 올 일이 없어 옆벽에 박히면 공허한 트랩이 된다.
	# 옆벽을 타고 천장(보스 뒷벽)까지 오른 뒤 뒷벽을 따라 안쪽으로 걸어와 좌/우 지점에 박힌다 (사용자 결정 2026-09-20).
	var ceiling_center_y: float = wall_inset
	var ceiling_inset: float = field_width * clamp(_get_float(controller, "SPIDER_MINE_CEILING_INSET_RATIO", 0.25), 0.0, 0.5)
	ceiling_inset = max(ceiling_inset, wall_inset)
	var ceiling_center_x: float = ceiling_inset if side == "left" else field_width - ceiling_inset
	# 풀블리드(1334): 비율 지점은 너무 안쪽이라(사용자 피드백 2026-09-21) 보스 레인 띠와 겹치는 HUD 장애물, 즉 좌 보스
	# 스킬카드 레일 / 우 활주구슬의 x 전폭 바로 안쪽(+여유)에 둔다. 장애물 x 전폭 안쪽이면 보스 로프 현(chord) 안쪽이기도
	# 하므로 보스 패들 가장자리가 항상 닿는다. 760 레거시/모바일·프레임 캐시 없는 픽스처는 비율 지점 그대로.
	var hud_bounds: Vector2 = resolve_ceiling_hud_bounds_for_owner(controller, owner, registry, field_width)
	var hud_clearance: float = _get_float(controller, "SPIDER_MINE_CEILING_HUD_CLEARANCE", 30.0)
	if side == "left" and is_finite(hud_bounds.x):
		ceiling_center_x = clampf(hud_bounds.x + hud_clearance, wall_inset, field_width * 0.5)
	elif side == "right" and is_finite(hud_bounds.y):
		ceiling_center_x = clampf(hud_bounds.y - hud_clearance, field_width * 0.5, field_width - wall_inset)

	var spawn_offset: float = mine_size + 10.0
	var start_x: float = player_pos.x - spawn_offset if side == "left" else player_pos.x + player_width + spawn_offset
	start_x = clamp(start_x, mine_size * 0.5 + 4.0, field_width - mine_size * 0.5 - 4.0)
	_get_array(controller, "spider_mines").append({
		"position": Vector2(start_x, floor_center_y),
		"wall_x": wall_center_x,
		"floor_y": floor_center_y,
		"ceiling_x": ceiling_center_x,
		"ceiling_y": ceiling_center_y,
		"mount": "floor",
		"state": "spawn",
		"delay_timer": _get_float(controller, "SPIDER_MINE_START_DELAY_FRAMES", 60.0),
		"flash_timer": _get_float(controller, "SPIDER_MINE_START_DELAY_FRAMES", 60.0),
		"side": side,
		"size": mine_size,
		"glow_phase": 0.0,
		"armed_elapsed": 0.0,
		"step_phase": 0.0,
		"embed_timer": 0.0,
		"embed_depth": 0.0,
		"embed_slam_timer": 0.0,
		"boss_width": boss_width,
	})


# 풀블리드 HUD 장애물 안쪽 경계(x 전폭 기준): 왼쪽 절반 장애물의 오른쪽 끝 최대값, 오른쪽 절반 장애물의 왼쪽 끝 최소값.
# 장애물은 부트 프리웜이 만든 공유 hud_obstacle_frame_cache 만 조회한다(핫 패스 지연 생성 없음, GRT-003). 레지스트리는
# 호출자가 준 것이 없으면 소유자의 gameplay_modules 를 쓴다(활성화 콜백 경로는 레지스트리를 넘기지 않는다).
func resolve_ceiling_hud_bounds_for_owner(controller: Object, owner: Object, registry: Object, field_width: float) -> Vector2:
	if not PlayfieldWidthPolicy.is_full_bleed(field_width):
		return Vector2(-INF, INF)
	var modules: Object = registry
	if modules == null:
		var owner_modules: Variant = BattleSceneOwnerReader.get_value(owner, "gameplay_modules", null)
		if owner_modules is Object:
			modules = owner_modules
	var cache: Object = HudObstacleFrameCache.resolve_shared(modules)
	if cache == null or not cache.has_method("get_obstacles"):
		return Vector2(-INF, INF)
	var boss_height: float = max(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_hitbox_height", 40.0)))
	var band := Rect2(0.0, PlayfieldWidthPolicy.get_boss_lane_y(field_width), field_width, boss_height)
	return resolve_ceiling_hud_bounds(cache.get_obstacles(owner, field_width, _get_float(controller, "FIELD_HEIGHT", 750.0)), band, field_width)


# 순수 기하. band(보스 레인 띠)와 세로로 겹치는 장애물만 세고, 로프 계약(현)과 달리 원 지름/사각 폭 전체를 쓴다:
# 귀주뢰는 천장 행(y 31)에 있어 현으로는 겹치지 않지만 "구슬/카드 위를 넘어가지 않는다" 는 x 전폭 기준이다.
static func resolve_ceiling_hud_bounds(obstacles: Array, band: Rect2, field_width: float) -> Vector2:
	var low: float = -INF
	var high: float = INF
	for obstacle in obstacles:
		if not (obstacle is Dictionary):
			continue
		var extent: Vector2 = _obstacle_x_extent_in_band(obstacle, band)
		if extent.x > extent.y:
			continue
		if (extent.x + extent.y) * 0.5 < field_width * 0.5:
			low = maxf(low, extent.y)
		else:
			high = minf(high, extent.x)
	return Vector2(low, high)


static func _obstacle_x_extent_in_band(obstacle: Dictionary, band: Rect2) -> Vector2:
	if str(obstacle.get("shape", "")) == "circle":
		var center: Vector2 = obstacle.get("center", Vector2.INF)
		var radius: float = float(obstacle.get("radius", 0.0))
		if center == Vector2.INF or radius <= 0.0:
			return Vector2(INF, -INF)
		if absf(center.y - clampf(center.y, band.position.y, band.end.y)) >= radius:
			return Vector2(INF, -INF)
		return Vector2(center.x - radius, center.x + radius)
	var rect: Rect2 = obstacle.get("rect", Rect2())
	if not rect.has_area() or rect.end.y <= band.position.y or rect.position.y >= band.end.y:
		return Vector2(INF, -INF)
	return Vector2(rect.position.x, rect.end.x)


func update_mines(controller: Object, owner: Object, registry: Object, delta: float) -> void:
	var fps_scale: float = delta * 60.0
	var field_width: float = _get_float(controller, "field_width", 760.0)
	var boss_pos: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "boss_pos", Vector2(field_width * 0.5 - 50.0, 25.0))
	var boss_width: float = max(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_paddle_width", 100.0)))
	var boss_height: float = max(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_hitbox_height", 40.0)))
	var boss_rect := Rect2(boss_pos, Vector2(boss_width, boss_height))
	var mines: Array = _get_array(controller, "spider_mines")
	var write_index := 0
	var any_walking: bool = false

	for read_index in range(mines.size()):
		var mine: Dictionary = mines[read_index]
		var state: String = str(mine.get("state", "spawn"))
		if state == "spawn":
			var delay_timer: float = float(mine.get("delay_timer", _get_float(controller, "SPIDER_MINE_START_DELAY_FRAMES", 60.0))) - fps_scale
			mine["delay_timer"] = delay_timer
			if delay_timer <= 0.0:
				mine["state"] = "floor"
				mine["flash_timer"] = 30.0
		elif state == "floor":
			any_walking = true
			mine["step_phase"] = float(mine.get("step_phase", 0.0)) + 0.42 * fps_scale
			var pos: Vector2 = _get_vector2(mine, "position", Vector2.ZERO)
			pos.y = float(mine.get("floor_y", pos.y))
			mine["position"] = pos
			if move_towards(mine, Vector2(float(mine.get("wall_x", pos.x)), float(mine.get("floor_y", pos.y))), _get_float(controller, "SPIDER_MINE_TRAVEL_SPEED", 11.0) * fps_scale):
				mine["state"] = "wall"
				mine["mount"] = "wall"
		elif state == "wall":
			any_walking = true
			mine["step_phase"] = float(mine.get("step_phase", 0.0)) + 0.38 * fps_scale
			var pos: Vector2 = _get_vector2(mine, "position", Vector2.ZERO)
			pos.x = float(mine.get("wall_x", pos.x))
			mine["position"] = pos
			if move_towards(mine, Vector2(float(mine.get("wall_x", pos.x)), float(mine.get("ceiling_y", pos.y))), _get_float(controller, "SPIDER_MINE_CLIMB_SPEED", 8.4) * fps_scale):
				mine["state"] = "ceiling"
				mine["mount"] = "ceiling"
		elif state == "ceiling":
			any_walking = true
			mine["step_phase"] = float(mine.get("step_phase", 0.0)) + 0.42 * fps_scale
			var pos: Vector2 = _get_vector2(mine, "position", Vector2.ZERO)
			pos.y = float(mine.get("ceiling_y", pos.y))
			mine["position"] = pos
			if move_towards(mine, Vector2(float(mine.get("ceiling_x", pos.x)), float(mine.get("ceiling_y", pos.y))), _get_float(controller, "SPIDER_MINE_TRAVEL_SPEED", 11.0) * fps_scale):
				mine["state"] = "embedding"
				mine["embed_timer"] = _get_float(controller, "SPIDER_MINE_EMBED_DELAY_FRAMES", 60.0)
		elif state == "embedding":
			var pos: Vector2 = Vector2(float(mine.get("ceiling_x", 0.0)), float(mine.get("ceiling_y", 0.0)))
			mine["position"] = pos
			mine["step_phase"] = float(mine.get("step_phase", 0.0)) + 0.12 * fps_scale
			var prev_timer: float = float(mine.get("embed_timer", 0.0))
			var embed_timer: float = prev_timer - fps_scale
			mine["embed_timer"] = embed_timer
			if embed_timer <= 0.0:
				mine["state"] = "armed"
				mine["embed_slam_timer"] = 10.0
				mine["embed_depth"] = _get_float(controller, "SPIDER_MINE_MAX_EMBED_DEPTH", 6.0)
				mine["step_phase"] = 0.0
				play_setup_audio(registry)
		elif state == "armed":
			var pos: Vector2 = Vector2(float(mine.get("ceiling_x", 0.0)), float(mine.get("ceiling_y", 0.0)))
			mine["position"] = pos
			var armed_elapsed: float = float(mine.get("armed_elapsed", 0.0)) + fps_scale
			mine["armed_elapsed"] = armed_elapsed
			mine["step_phase"] = float(mine.get("step_phase", 0.0)) + 0.05 * fps_scale
			var embed_slam_timer: float = float(mine.get("embed_slam_timer", 0.0))
			if embed_slam_timer > 0.0:
				embed_slam_timer = max(0.0, embed_slam_timer - fps_scale)
				mine["embed_slam_timer"] = embed_slam_timer
				mine["embed_depth"] = _get_float(controller, "SPIDER_MINE_MAX_EMBED_DEPTH", 6.0) * (embed_slam_timer / 10.0)
			else:
				mine["embed_depth"] = max(2.5, float(mine.get("embed_depth", 0.0)) * pow(0.90, fps_scale))
			if armed_elapsed >= _get_float(controller, "SPIDER_MINE_SELF_DESTRUCT_FRAMES", 240.0):
				trigger_explosion(controller, owner, registry, mine, "timer")
			elif get_mine_trigger_rect(controller, mine).intersects(boss_rect):
				trigger_explosion(controller, owner, registry, mine, "boss")
		elif state == "exploding":
			var explosion_timer: float = float(mine.get("explosion_timer", _get_float(controller, "SPIDER_MINE_EXPLOSION_DURATION_FRAMES", 22.0))) - fps_scale
			if explosion_timer <= 0.0:
				continue
			mine["explosion_timer"] = explosion_timer

		mine["glow_phase"] = float(mine.get("glow_phase", 0.0)) + 0.08 * fps_scale
		mine["flash_timer"] = max(0.0, float(mine.get("flash_timer", 0.0)) - fps_scale)
		mines[write_index] = mine
		write_index += 1

	if write_index < mines.size():
		mines.resize(write_index)
	sync_walk_audio(registry, any_walking)
	update_slow(controller, delta)


func move_towards(mine: Dictionary, target: Vector2, speed: float) -> bool:
	var pos: Vector2 = _get_vector2(mine, "position", target)
	var delta_pos: Vector2 = target - pos
	var distance: float = delta_pos.length()
	if distance <= speed or distance <= 0.001:
		mine["position"] = target
		return true
	mine["position"] = pos + delta_pos / distance * speed
	return false


func get_mine_rect(controller: Object, mine: Dictionary) -> Rect2:
	var size: float = float(mine.get("size", _get_float(controller, "SPIDER_MINE_SIZE", 26.0)))
	var center: Vector2 = _get_vector2(mine, "position", Vector2.ZERO) + get_embed_offset(mine)
	return Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size))


# 천장(보스 뒷벽)에 박힌 귀주뢰는 몸통 사각(y 12~38)만으로는 보스 레인(y 25/49 + 40)에 닿지 않는다.
# 아래(보스 레인 쪽)로 뻗는 감지 폭을 더해 보스가 그 밑을 지나면 터진다. 옆벽/바닥 마운트는 몸통 사각 그대로.
func get_mine_trigger_rect(controller: Object, mine: Dictionary) -> Rect2:
	var rect: Rect2 = get_mine_rect(controller, mine)
	if get_mount(mine) == "ceiling":
		rect.size.y += max(0.0, _get_float(controller, "SPIDER_MINE_CEILING_TRIGGER_REACH", 40.0))
	return rect


# 귀주뢰가 붙어 있는 면. 런타임 사전은 update 가 "floor" / "wall" / "ceiling" 을 기록하고,
# mount 키가 없는 레거시 사전(옛 픽스처·캡처 도구)은 옆벽 x 에 붙어 있던 상태를 옆벽으로 추론한다.
static func get_mount(mine: Dictionary, state_override: String = "") -> String:
	var mount: String = str(mine.get("mount", ""))
	if mount != "":
		return mount
	var state: String = state_override if state_override != "" else str(mine.get("state", "spawn"))
	if state == "ceiling":
		return "ceiling"
	if state == "wall" or state == "embedding" or state == "armed":
		return "wall"
	if state == "exploding":
		var position: Vector2 = _get_vector2(mine, "position", Vector2.ZERO)
		if is_equal_approx(position.x, float(mine.get("wall_x", position.x))):
			return "wall"
	return "floor"


# 박힘(slam) 깊이는 붙어 있는 면 쪽으로 들어간다: 천장이면 위(-y), 그 외는 레거시 그대로 아래(+y).
static func get_embed_offset(mine: Dictionary) -> Vector2:
	var depth: float = float(mine.get("embed_depth", 0.0))
	return Vector2(0.0, -depth if get_mount(mine) == "ceiling" else depth)


func trigger_explosion(controller: Object, owner: Object, registry: Object, mine: Dictionary, reason: String) -> void:
	if str(mine.get("state", "")) == "exploding":
		return
	mine["state"] = "exploding"
	mine["explosion_timer"] = _get_float(controller, "SPIDER_MINE_EXPLOSION_DURATION_FRAMES", 22.0)
	mine["max_explosion_timer"] = _get_float(controller, "SPIDER_MINE_EXPLOSION_DURATION_FRAMES", 22.0)
	var impact_pos: Vector2 = _get_vector2(mine, "position", Vector2.ZERO) + get_embed_offset(mine)
	spawn_particles(controller, impact_pos)

	if reason == "boss":
		apply_boss_effect(controller, owner, impact_pos)

	var feedback: Object = _get_instance(registry, "battle_feedback_state")
	if feedback != null and feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(0.18 if reason == "boss" else 0.08, 5.0 if reason == "boss" else 2.0)
	var audio: Object = _get_instance(registry, "game_audio")
	if audio != null and audio.has_method("play_grenade_explosion"):
		audio.play_grenade_explosion()


func apply_boss_effect(controller: Object, owner: Object, impact_pos: Vector2) -> void:
	if owner == null:
		return
	var field_width: float = _get_float(controller, "field_width", 760.0)
	var boss_pos: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "boss_pos", Vector2(field_width * 0.5 - 50.0, 25.0))
	var boss_width: float = max(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_paddle_width", 100.0)))
	var boss_center_x: float = boss_pos.x + boss_width * 0.5
	var edge_margin: float = max(10.0, boss_width * 0.5)
	var knockback_direction: float = 1.0
	if boss_pos.x <= edge_margin:
		knockback_direction = 1.0
	elif boss_pos.x + boss_width >= field_width - edge_margin:
		knockback_direction = -1.0
	else:
		knockback_direction = 1.0 if impact_pos.x < boss_center_x else -1.0
	_set_float(
		controller,
		"grenade_boss_stun_timer_frames",
		max(_get_float(controller, "grenade_boss_stun_timer_frames"), _get_float(controller, "SPIDER_MINE_BOSS_STUN_FRAMES", 6.0))
	)
	_set_float(
		controller,
		"grenade_boss_knockback_timer_frames",
		max(_get_float(controller, "grenade_boss_knockback_timer_frames"), _get_float(controller, "SPIDER_MINE_BOSS_STUN_FRAMES", 6.0))
	)
	var knockback_vel: float = knockback_direction * _get_float(controller, "SPIDER_MINE_BOSS_KNOCKBACK_POWER", 33.33)
	if abs(knockback_vel) >= abs(_get_float(controller, "grenade_boss_knockback_vel")):
		_set_float(controller, "grenade_boss_knockback_vel", knockback_vel)
	_set_float(controller, "spider_mine_slow_timer_frames", _get_float(controller, "SPIDER_MINE_SLOW_DURATION_FRAMES", 180.0))
	_set_float(controller, "spider_mine_slow_text_timer_frames", _get_float(controller, "SPIDER_MINE_TEXT_DURATION_FRAMES", 60.0))


func update_slow(controller: Object, delta: float) -> void:
	var fps_scale: float = delta * 60.0
	var slow_timer: float = _get_float(controller, "spider_mine_slow_timer_frames")
	if slow_timer > 0.0:
		_set_float(controller, "spider_mine_slow_timer_frames", max(0.0, slow_timer - fps_scale))
	var text_timer: float = _get_float(controller, "spider_mine_slow_text_timer_frames")
	if text_timer > 0.0:
		_set_float(controller, "spider_mine_slow_text_timer_frames", max(0.0, text_timer - fps_scale))


func spawn_particles(controller: Object, pos: Vector2) -> void:
	var colors := [
		Color(255.0 / 255.0, 160.0 / 255.0, 90.0 / 255.0, 1.0),
		Color(255.0 / 255.0, 230.0 / 255.0, 180.0 / 255.0, 1.0),
		Color(150.0 / 255.0, 110.0 / 255.0, 220.0 / 255.0, 1.0),
		Color(70.0 / 255.0, 80.0 / 255.0, 120.0 / 255.0, 1.0),
	]
	var particles: Array = _get_array(controller, "spider_mine_particles")
	for _i in range(int(_get_float(controller, "SPIDER_MINE_PARTICLE_COUNT", 16.0))):
		var angle: float = randf_range(0.0, TAU)
		var speed: float = randf_range(2.0, 10.0)
		particles.append({
			"position": pos + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)),
			"velocity": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -2.0),
			"life_frames": randf_range(18.0, 34.0),
			"max_life_frames": 34.0,
			"size": randf_range(2.0, 6.0),
			"color": colors[randi() % colors.size()],
		})


func update_particles(controller: Object, delta: float) -> void:
	var particles: Array = _get_array(controller, "spider_mine_particles")
	if particles.is_empty():
		return
	var fps_scale: float = delta * 60.0
	var write_index := 0
	for read_index in range(particles.size()):
		var particle: Dictionary = particles[read_index]
		var life_frames: float = float(particle.get("life_frames", 0.0)) - fps_scale
		if life_frames <= 0.0:
			continue
		var pos: Vector2 = _get_vector2(particle, "position", Vector2.ZERO)
		var velocity: Vector2 = _get_vector2(particle, "velocity", Vector2.ZERO)
		pos += velocity * fps_scale
		velocity.y += 0.22 * fps_scale
		velocity.x *= pow(0.97, fps_scale)
		particle["life_frames"] = life_frames
		particle["position"] = pos
		particle["velocity"] = velocity
		particle["size"] = max(0.5, float(particle.get("size", 3.0)) * pow(0.98, fps_scale))
		particles[write_index] = particle
		write_index += 1
	if write_index < particles.size():
		particles.resize(write_index)


func play_setup_audio(registry: Object) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	if audio.has_method("play_spider_mine_setup"):
		audio.play_spider_mine_setup()
	elif audio.has_method("play_paddle_hit"):
		audio.play_paddle_hit()
	elif audio.has_method("play_active_item"):
		audio.play_active_item()


func sync_walk_audio(registry: Object, active: bool) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	if audio.has_method("sync_spider_mine_walk_loop"):
		audio.sync_spider_mine_walk_loop(active)
	elif active and audio.has_method("play_spider_mine_walk_loop"):
		audio.play_spider_mine_walk_loop()
	elif not active and audio.has_method("stop_spider_mine_walk_loop"):
		audio.stop_spider_mine_walk_loop()


func _get_array(source: Object, key: String) -> Array:
	if source == null:
		return []
	var value: Variant = source.get(key)
	if value is Array:
		return value
	return []


func _get_float(source: Object, key: String, fallback: float = 0.0) -> float:
	if source == null:
		return fallback
	var value: Variant = source.get(key)
	if value is float or value is int:
		return float(value)
	return fallback


func _set_float(source: Object, key: String, value: float) -> void:
	if source == null:
		return
	source.set(key, value)


static func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)

extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const BallRenderInterpolation := preload("res://scripts/ball/ball_render_interpolation.gd")
const LingpetGhostSummonRenderer := preload("res://scripts/lingpet/lingpet_ghost_summon_renderer.gd")
const LingpetGhostSummonPayloadFactory := preload("res://scripts/lingpet/lingpet_ghost_summon_payload_factory.gd")
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")

const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0
const GAME_LEFT := 0.0
const GAME_RIGHT := FIELD_WIDTH
const GHOST_WIDTH := 80.0
const GHOST_HEIGHT := 40.0
const EMERGE_DURATION := 0.8
const ACTIVE_DURATION := 5.0
const DEATH_DURATION := 0.6
const EAT_DURATION := 1.5
const EAT_GROW_INTERVAL := 0.1
const EAT_GROW_RATE := 0.03
const TELEPORT_DISAPPEAR_DUR := 0.3
const TELEPORT_APPEAR_DUR := 0.4
const CONSECUTIVE_CATCH_WINDOW := 0.5
const BALL_RADIUS_FALLBACK := 14.3
const PARTICLE_MAX := 96
const RELEASE_MIN_SPEED := 6.0
const RELEASE_MIN_VERTICAL_SPEED := 4.0
const GHOST_Y_POSITIONS := [325.0, 425.0]
const RELEASE_SPEED_MULTIPLIER_BY_LEVEL := [1.0, 1.55, 2.25]
const TELEPORT_FAR_FROM_BOSS_CHANCE_BY_LEVEL := [0.15, 0.524, 1.0]
const TELEPORT_FAR_FROM_BOSS_MIN_DISTANCE_BY_LEVEL := [150.0, 198.4, 260.0]
const TELEPORT_MIN_DISTANCE_FROM_CURRENT := 100.0
const TELEPORT_EDGE_MARGIN := 60.0

const TELEPORT_PHASE_DISAPPEAR := "disappear"
const TELEPORT_PHASE_APPEAR := "appear"
const TELEPORT_PHASE_RELEASE := "release"

const LAUNCH_FLASH_DURATION := 0.18

var _active := false
var _elapsed := 0.0
var _launch_origin := Vector2.ZERO
var _release_dir := -1.0
var _ghosts: Array[Dictionary] = []
var _dying_ghosts: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _teleport_particles: Array[Dictionary] = []
var _ball_hidden := false
var _hidden_ball_pos := Vector2.ZERO
var _saved_ball_vel := Vector2.ZERO
var _eating_ball := false
var _eating_ghost_id := -1
var _time_since_release := 999.0
var _release_count := 0
var _catch_count := 0
var _last_release_pos := Vector2.ZERO
var _last_release_vel := Vector2.ZERO
var _last_audio_registry: Object = null
var _launch_flash_timer := 0.0
var _active_skill_level := 1
var _renderer: Object = LingpetGhostSummonRenderer.new()


var _game_right := GAME_RIGHT


func reset() -> void:
	_active = false
	_elapsed = 0.0
	_launch_origin = Vector2.ZERO
	_release_dir = -1.0
	_active_skill_level = 1
	_ghosts.clear()
	_dying_ghosts.clear()
	_particles.clear()
	_teleport_particles.clear()
	_ball_hidden = false
	_hidden_ball_pos = Vector2.ZERO
	_saved_ball_vel = Vector2.ZERO
	_eating_ball = false
	_eating_ghost_id = -1
	_time_since_release = 999.0
	_last_release_pos = Vector2.ZERO
	_last_release_vel = Vector2.ZERO
	_launch_flash_timer = 0.0
	# Per-cast metrics: reset() runs at every launch(), so these must clear too or the
	# snapshot/debug catch/release counters accumulate across casts.
	_catch_count = 0
	_release_count = 0


func cancel(owner: Object = null, _registry: Object = null) -> void:
	_clear_owner_ball_hold(owner)
	reset()


func prewarm() -> void:
	pass


func launch(origin: Vector2, _owner: Object = null, launch_context: Dictionary = {}) -> bool:
	_game_right = PlayfieldWidthPolicy.get_width(_owner)
	reset()
	_active = true
	_elapsed = 0.0
	_active_skill_level = _get_active_skill_level(launch_context)
	_launch_origin = Vector2(clampf(origin.x, GAME_LEFT + 20.0, _game_right - 20.0), clampf(origin.y, 0.0, FIELD_HEIGHT))
	_release_dir = 1.0 if bool(launch_context.get("caster_is_top", false)) else -1.0
	for idx in range(GHOST_Y_POSITIONS.size()):
		_ghosts.append(_make_ghost(idx, _launch_origin, float(GHOST_Y_POSITIONS[idx])))
	_spawn_launch_particles(_launch_origin)
	_launch_flash_timer = LAUNCH_FLASH_DURATION
	return true


func update(delta: float, owner: Object, registry: Object = null, _launch_context: Dictionary = {}) -> void:
	_game_right = PlayfieldWidthPolicy.get_width(owner)
	_last_audio_registry = registry
	var safe_delta: float = maxf(0.0, delta)
	_time_since_release += safe_delta
	_launch_flash_timer = maxf(0.0, _launch_flash_timer - safe_delta)
	if _ball_hidden:
		_hold_owner_ball(owner, _hidden_ball_pos)
	if _active:
		_elapsed += safe_delta
		_update_ghosts(safe_delta, owner, registry)
		if _elapsed >= ACTIVE_DURATION:
			_end_effect(owner, registry)
	_update_lingering(safe_delta)


func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null:
		return
	_renderer.draw_ghost_summon(
		canvas,
		shake_offset,
		_particles,
		_teleport_particles,
		_launch_flash_timer,
		_launch_origin,
		LAUNCH_FLASH_DURATION,
		_dying_ghosts,
		DEATH_DURATION,
		_ghosts,
		EMERGE_DURATION,
		TELEPORT_DISAPPEAR_DUR,
		TELEPORT_APPEAR_DUR
	)


func has_visible_effects() -> bool:
	return _active or not _ghosts.is_empty() or not _dying_ghosts.is_empty() or not _particles.is_empty() or not _teleport_particles.is_empty() or _ball_hidden or _launch_flash_timer > 0.0


func is_active() -> bool:
	return _active or _ball_hidden or not _ghosts.is_empty()


func get_catch_count_for_tests() -> int:
	return _catch_count


func get_release_count_for_tests() -> int:
	return _release_count


func get_snapshot() -> Dictionary:
	return {
		"ghost_summon_active": _active,
		"ghost_summon_elapsed": _elapsed,
		"ghost_summon_launch_origin": _launch_origin,
		"ghost_summon_ghost_count": _ghosts.size(),
		"ghost_summon_ghost_positions": _get_ghost_positions(),
		"ghost_summon_target_positions": _get_ghost_target_positions(),
		"ghost_summon_ball_hidden": _ball_hidden,
		"ghost_summon_hidden_ball_pos": _hidden_ball_pos,
		"ghost_summon_eating_active": _eating_ball,
		"ghost_summon_eating_ghost_id": _eating_ghost_id,
		"ghost_summon_catch_count": _catch_count,
		"ghost_summon_release_count": _release_count,
		"ghost_summon_last_release_pos": _last_release_pos,
		"ghost_summon_last_release_vel": _last_release_vel,
		"ghost_summon_active_skill_level": _active_skill_level,
		"ghost_summon_release_speed_multiplier": _get_release_speed_multiplier(),
		"ghost_summon_far_teleport_chance": _get_far_teleport_chance(),
		"ghost_summon_far_teleport_min_distance": _get_far_teleport_min_distance(),
		"ghost_summon_particle_count": _particles.size() + _teleport_particles.size(),
		"ghost_summon_dying_count": _dying_ghosts.size(),
	}


func _make_ghost(index: int, origin: Vector2, target_y: float) -> Dictionary:
	return LingpetGhostSummonPayloadFactory.build_ghost(index, origin, target_y, GAME_LEFT, _game_right)


func _update_ghosts(delta: float, owner: Object, registry: Object) -> void:
	if delta <= 0.0:
		return
	for ghost_value in _ghosts:
		var ghost := ghost_value as Dictionary
		ghost["hit_cooldown"] = maxf(0.0, float(ghost.get("hit_cooldown", 0.0)) - delta)
		ghost["phase"] = float(ghost.get("phase", 0.0)) + delta * 4.0
		if bool(ghost.get("teleporting", false)):
			_update_teleporting_ghost(ghost, delta, owner)
		elif bool(ghost.get("eating", false)):
			_update_eating_ghost(ghost, delta, owner, registry)
		else:
			_update_roaming_ghost(ghost, delta, owner, registry)


func _update_roaming_ghost(ghost: Dictionary, delta: float, owner: Object, registry: Object) -> void:
	var spawn_time: float = float(ghost.get("spawn_time", 0.0)) + delta
	ghost["spawn_time"] = spawn_time
	var pos: Vector2 = _get_dict_vector2(ghost, "pos", Vector2.ZERO)
	var target_pos: Vector2 = _get_dict_vector2(ghost, "target_pos", pos)
	if spawn_time < EMERGE_DURATION:
		var emerge_t: float = clampf(spawn_time / EMERGE_DURATION, 0.0, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - emerge_t, 2.5)
		pos = _get_dict_vector2(ghost, "start_pos", pos).lerp(target_pos, ease_t)
		ghost["pos"] = pos
		if randf() < 0.60:
			_add_particle(pos + Vector2(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0)), Vector2(randf_range(-10.0, 10.0), randf_range(-80.0, -35.0)), randf_range(0.3, 0.7), randf_range(2.0, 5.0), Color(0.45, 1.0, 0.86, randf_range(0.42, 0.72)))
		return

	var vx: float = float(ghost.get("vx", 0.0))
	if _is_ball_trackable(owner):
		var ball_pos: Vector2 = _get_owner_vector2(owner, "ball_pos", pos)
		var dx: float = ball_pos.x - pos.x
		if absf(dx) > 5.0:
			vx += 0.4 if dx > 0.0 else -0.4
		else:
			vx *= 0.92
	else:
		vx += randf_range(-0.2, 0.2)
	pos.x += vx * delta * 60.0
	if pos.x - GHOST_WIDTH * 0.5 < GAME_LEFT:
		pos.x = GAME_LEFT + GHOST_WIDTH * 0.5
		vx = absf(vx) * 0.5
	elif pos.x + GHOST_WIDTH * 0.5 > _game_right:
		pos.x = _game_right - GHOST_WIDTH * 0.5
		vx = -absf(vx) * 0.5
	if absf(vx) > 10.0:
		vx = signf(vx) * 10.0
	ghost["vx"] = vx
	ghost["pos"] = pos
	if randf() < 0.15:
		_add_particle(pos + Vector2(randf_range(-30.0, 30.0), randf_range(-10.0, 10.0)), Vector2(randf_range(-12.0, 12.0), randf_range(-70.0, -25.0)), randf_range(0.5, 1.2), randf_range(2.0, 4.0), Color(0.55, 1.0, 0.9, randf_range(0.35, 0.62)))
	_try_catch_ball(ghost, owner, registry)


func _update_eating_ghost(ghost: Dictionary, delta: float, owner: Object, registry: Object) -> void:
	var pos: Vector2 = _get_dict_vector2(ghost, "pos", _hidden_ball_pos)
	var eat_timer: float = float(ghost.get("eat_timer", 0.0)) + delta
	var grow_acc: float = float(ghost.get("eat_grow_acc", 0.0)) + delta
	var eat_scale: float = float(ghost.get("eat_scale", 1.0))
	while grow_acc >= EAT_GROW_INTERVAL:
		grow_acc -= EAT_GROW_INTERVAL
		eat_scale += EAT_GROW_RATE
	ghost["eat_timer"] = eat_timer
	ghost["eat_grow_acc"] = grow_acc
	ghost["eat_scale"] = eat_scale
	ghost["eat_bulge_phase"] = float(ghost.get("eat_bulge_phase", 0.0)) + delta * 12.0
	ghost["vx"] = float(ghost.get("vx", 0.0)) * 0.85
	_hidden_ball_pos = pos
	if _ball_hidden:
		_hidden_ball_pos = pos
	if eat_timer >= 0.7 and not bool(ghost.get("swallow_sound_played", false)):
		ghost["swallow_sound_played"] = true
		_play_audio(registry, "play_stage3_kuromi_swallow")
	if randf() < 0.4:
		_add_particle(pos + Vector2(randf_range(-20.0, 20.0), randf_range(-15.0, 15.0)), Vector2(randf_range(-8.0, 8.0), randf_range(-92.0, -35.0)), randf_range(0.3, 0.8), randf_range(2.0, 5.0), Color(0.62, 1.0, 0.9, randf_range(0.48, 0.78)))
	if eat_timer >= EAT_DURATION:
		_begin_ghost_teleport(ghost, owner)


func _update_teleporting_ghost(ghost: Dictionary, delta: float, owner: Object) -> void:
	var phase_name := str(ghost.get("teleport_phase", ""))
	var timer: float = float(ghost.get("teleport_timer", 0.0)) + delta
	ghost["teleport_timer"] = timer
	var pos: Vector2 = _get_dict_vector2(ghost, "pos", _hidden_ball_pos)
	if phase_name == TELEPORT_PHASE_DISAPPEAR:
		var disappear_t: float = clampf(timer / TELEPORT_DISAPPEAR_DUR, 0.0, 1.0)
		if randf() < 0.8:
			_spawn_teleport_particle(_get_dict_vector2(ghost, "pre_teleport_pos", pos), 1.0 - disappear_t, true)
		if timer >= TELEPORT_DISAPPEAR_DUR:
			ghost["teleport_phase"] = TELEPORT_PHASE_APPEAR
			ghost["teleport_timer"] = 0.0
			pos.x = float(ghost.get("teleport_target_x", pos.x))
			pos.y = _get_dict_vector2(ghost, "target_pos", pos).y
			ghost["pos"] = pos
			_hidden_ball_pos = pos
	elif phase_name == TELEPORT_PHASE_APPEAR:
		var appear_t: float = clampf(timer / TELEPORT_APPEAR_DUR, 0.0, 1.0)
		if randf() < 0.8:
			_spawn_teleport_particle(pos, appear_t, false)
		if timer >= TELEPORT_APPEAR_DUR:
			ghost["teleport_phase"] = TELEPORT_PHASE_RELEASE
			ghost["teleport_timer"] = 0.0
	elif phase_name == TELEPORT_PHASE_RELEASE:
		_release_ball_from_ghost(ghost, owner)
		ghost["teleporting"] = false
		ghost["teleport_phase"] = ""
		ghost["eating"] = false
		ghost["eat_scale"] = 1.0
		ghost["eat_timer"] = 0.0
		ghost["hit_cooldown"] = 0.5
		_eating_ball = false
		_eating_ghost_id = -1


func _try_catch_ball(ghost: Dictionary, owner: Object, registry: Object) -> void:
	if owner == null or _ball_hidden or _eating_ball:
		return
	if not bool(owner.get("ball_active")):
		return
	if float(ghost.get("hit_cooldown", 0.0)) > 0.0:
		return
	var ghost_rect: Rect2 = _get_ghost_rect(ghost)
	var ball_size: float = maxf(1.0, float(owner.get("ball_size")) if owner.get("ball_size") != null else BALL_RADIUS_FALLBACK * 2.0)
	var ball_pos: Vector2 = _get_owner_vector2(owner, "ball_pos", Vector2.ZERO)
	var ball_rect := Rect2(ball_pos - Vector2(ball_size * 0.5, ball_size * 0.5), Vector2(ball_size, ball_size))
	if not ghost_rect.intersects(ball_rect):
		return
	var consecutive: bool = _time_since_release < CONSECUTIVE_CATCH_WINDOW
	_saved_ball_vel = _get_owner_vector2(owner, "ball_vel", Vector2.ZERO)
	_hidden_ball_pos = _get_dict_vector2(ghost, "pos", ball_pos)
	_ball_hidden = true
	_eating_ball = true
	_eating_ghost_id = int(ghost.get("id", -1))
	_catch_count += 1
	ghost["eating"] = true
	ghost["eat_timer"] = 0.0
	ghost["eat_scale"] = 1.0
	ghost["eat_grow_acc"] = 0.0
	ghost["eat_bulge_phase"] = 0.0
	ghost["hit_cooldown"] = 99.0
	ghost["swallow_sound_played"] = false
	_hold_owner_ball(owner, _hidden_ball_pos)
	if consecutive:
		_begin_ghost_teleport(ghost, owner)
	_play_audio(registry, "play_stage3_kuromi_tongue")


func _begin_ghost_teleport(ghost: Dictionary, owner: Object) -> void:
	var pos: Vector2 = _get_dict_vector2(ghost, "pos", _hidden_ball_pos)
	ghost["teleporting"] = true
	ghost["teleport_phase"] = TELEPORT_PHASE_DISAPPEAR
	ghost["teleport_timer"] = 0.0
	ghost["pre_teleport_pos"] = pos
	ghost["teleport_target_x"] = _pick_teleport_target_x(pos.x, owner)


func _release_ball_from_ghost(ghost: Dictionary, owner: Object) -> void:
	var release_pos: Vector2 = _get_dict_vector2(ghost, "pos", _hidden_ball_pos)
	_release_owner_ball(owner, release_pos, _get_saved_release_velocity())


func _get_saved_release_velocity() -> Vector2:
	var release_vel := Vector2(0.0, maxf(RELEASE_MIN_SPEED, RELEASE_MIN_VERTICAL_SPEED) * _release_dir)
	if _saved_ball_vel.length_squared() > 0.0001:
		release_vel = _saved_ball_vel
		release_vel.y = maxf(absf(release_vel.y), RELEASE_MIN_VERTICAL_SPEED) * _release_dir
		if release_vel.length() < RELEASE_MIN_SPEED:
			release_vel.y = maxf(absf(release_vel.y), RELEASE_MIN_SPEED) * _release_dir
	return release_vel * _get_release_speed_multiplier()


func _pick_teleport_target_x(current_x: float, owner: Object) -> float:
	var min_x := GAME_LEFT + TELEPORT_EDGE_MARGIN
	var max_x := _game_right - TELEPORT_EDGE_MARGIN
	var use_far_from_boss := randf() < _get_far_teleport_chance()
	var ranges: Array[Vector2] = []
	if use_far_from_boss:
		ranges = _get_far_teleport_ranges(owner, min_x, max_x)
	if ranges.is_empty():
		ranges.append(Vector2(min_x, max_x))
	for _attempt in range(32):
		var new_x := _sample_x_from_ranges(ranges)
		if absf(new_x - current_x) >= TELEPORT_MIN_DISTANCE_FROM_CURRENT:
			return new_x
	return _pick_farthest_range_edge(ranges, current_x)


func _get_far_teleport_ranges(owner: Object, min_x: float, max_x: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var boss_center_x := _get_boss_center_x(owner)
	var min_distance := _get_far_teleport_min_distance()
	var left_max := minf(max_x, boss_center_x - min_distance)
	if left_max >= min_x:
		result.append(Vector2(min_x, left_max))
	var right_min := maxf(min_x, boss_center_x + min_distance)
	if right_min <= max_x:
		result.append(Vector2(right_min, max_x))
	return result


func _sample_x_from_ranges(ranges: Array[Vector2]) -> float:
	if ranges.is_empty():
		return randf_range(GAME_LEFT + TELEPORT_EDGE_MARGIN, _game_right - TELEPORT_EDGE_MARGIN)
	var range_value: Vector2 = ranges[randi() % ranges.size()]
	return randf_range(range_value.x, range_value.y)


func _pick_farthest_range_edge(ranges: Array[Vector2], current_x: float) -> float:
	if ranges.is_empty():
		return clampf(current_x, GAME_LEFT + TELEPORT_EDGE_MARGIN, _game_right - TELEPORT_EDGE_MARGIN)
	var best_x := ranges[0].x
	var best_distance := -1.0
	for range_value in ranges:
		for candidate_x in [range_value.x, range_value.y]:
			var distance := absf(float(candidate_x) - current_x)
			if distance > best_distance:
				best_distance = distance
				best_x = float(candidate_x)
	return best_x


func _get_boss_center_x(owner: Object) -> float:
	var boss_pos: Vector2 = _get_owner_vector2(owner, "boss_pos", Vector2(FIELD_WIDTH * 0.5 - 50.0, 25.0))
	var boss_width := _get_owner_float(owner, "boss_paddle_width", 100.0)
	return boss_pos.x + boss_width * 0.5


func _get_release_speed_multiplier() -> float:
	return _get_level_array_value(RELEASE_SPEED_MULTIPLIER_BY_LEVEL, 1.0)


func _get_far_teleport_chance() -> float:
	return clampf(_get_level_array_value(TELEPORT_FAR_FROM_BOSS_CHANCE_BY_LEVEL, 0.15), 0.0, 1.0)


func _get_far_teleport_min_distance() -> float:
	return _get_level_array_value(TELEPORT_FAR_FROM_BOSS_MIN_DISTANCE_BY_LEVEL, 150.0)


func _get_level_array_value(values: Array, fallback: float) -> float:
	return float(LingpetCatalog.resolve_level_array_value(values, _active_skill_level, fallback))


func _get_active_skill_level(launch_context: Dictionary) -> int:
	return LingpetCatalog.normalize_effective_skill_level(int(launch_context.get("active_skill_level", launch_context.get("skill_level", 1))))


func _release_owner_ball(owner: Object, release_pos: Vector2, release_vel: Vector2) -> void:
	_ball_hidden = false
	_hidden_ball_pos = release_pos
	_time_since_release = 0.0
	_release_count += 1
	_last_release_pos = release_pos
	_last_release_vel = release_vel
	if owner == null:
		return
	owner.set("ball_pos", release_pos)
	owner.set("ball_vel", release_vel)
	owner.set("skip_ball_motion_step", false)
	owner.set("stage3_kuromi_ball_hidden", false)
	BallRenderInterpolation.reset_ball_interpolation_on_owner(owner)


func _end_effect(owner: Object, registry: Object) -> void:
	if not _active:
		return
	_active = false
	if _ball_hidden:
		var release_pos := _hidden_ball_pos
		for ghost_value in _ghosts:
			var ghost := ghost_value as Dictionary
			if int(ghost.get("id", -1)) == _eating_ghost_id:
				release_pos = _get_dict_vector2(ghost, "pos", release_pos)
				break
		_release_owner_ball(owner, release_pos, _get_saved_release_velocity())
	_eating_ball = false
	_eating_ghost_id = -1
	for ghost_value in _ghosts:
		var ghost := ghost_value as Dictionary
		_dying_ghosts.append(LingpetGhostSummonPayloadFactory.build_dying_ghost(
			_get_dict_vector2(ghost, "pos", Vector2.ZERO),
			float(ghost.get("phase", 0.0))
		))
	_ghosts.clear()
	_play_audio(registry, "play_lingpet_ghost_summon_out")


func _update_lingering(delta: float) -> void:
	if not _dying_ghosts.is_empty():
		var kept_dying: Array[Dictionary] = []
		for dying_value in _dying_ghosts:
			var dying := dying_value as Dictionary
			var timer: float = float(dying.get("death_timer", 0.0)) + delta
			dying["death_timer"] = timer
			if timer <= DEATH_DURATION:
				var pos: Vector2 = _get_dict_vector2(dying, "pos", Vector2.ZERO)
				if randf() < 0.70:
					_add_particle(pos + Vector2(randf_range(-28.0, 28.0), randf_range(-18.0, 18.0)), Vector2(randf_range(-40.0, 40.0), randf_range(-110.0, -25.0)), randf_range(0.25, 0.55), randf_range(2.0, 5.0), Color(0.50, 0.98, 0.86, randf_range(0.35, 0.70)))
				kept_dying.append(dying)
		_dying_ghosts = kept_dying
	_update_particles_array(_particles, delta)
	_update_particles_array(_teleport_particles, delta)


func _hold_owner_ball(owner: Object, hold_pos: Vector2) -> void:
	if owner == null:
		return
	owner.set("ball_pos", hold_pos)
	owner.set("ball_vel", Vector2.ZERO)
	owner.set("skip_ball_motion_step", true)
	owner.set("stage3_kuromi_ball_hidden", true)


func _clear_owner_ball_hold(owner: Object) -> void:
	if owner == null:
		return
	owner.set("skip_ball_motion_step", false)
	owner.set("stage3_kuromi_ball_hidden", false)
	BallRenderInterpolation.reset_ball_interpolation_on_owner(owner)


func _is_ball_trackable(owner: Object) -> bool:
	if owner == null or _ball_hidden:
		return false
	return bool(owner.get("ball_active"))


func _get_ghost_rect(ghost: Dictionary) -> Rect2:
	var pos: Vector2 = _get_dict_vector2(ghost, "pos", Vector2.ZERO)
	var scale_value: float = maxf(0.2, float(ghost.get("eat_scale", 1.0)))
	var size := Vector2(GHOST_WIDTH, GHOST_HEIGHT) * scale_value
	return Rect2(pos - size * 0.5, size)




func _spawn_launch_particles(origin: Vector2) -> void:
	for _idx in range(22):
		var angle := randf_range(0.0, TAU)
		var speed := randf_range(40.0, 170.0)
		_add_particle(origin, Vector2(cos(angle), sin(angle)) * speed, randf_range(0.35, 0.9), randf_range(2.0, 6.0), Color(0.50, 1.0, 0.86, randf_range(0.38, 0.72)))


func _spawn_teleport_particle(origin: Vector2, ratio: float, inward: bool) -> void:
	_teleport_particles.append(LingpetGhostSummonPayloadFactory.build_teleport_particle(origin, ratio, inward))
	while _teleport_particles.size() > PARTICLE_MAX:
		_teleport_particles.remove_at(0)


func _add_particle(pos: Vector2, vel: Vector2, life: float, size: float, color_value: Color) -> void:
	_particles.append(LingpetGhostSummonPayloadFactory.build_particle(pos, vel, life, size, color_value))
	while _particles.size() > PARTICLE_MAX:
		_particles.remove_at(0)


func _update_particles_array(particles: Array[Dictionary], delta: float) -> void:
	var kept: Array[Dictionary] = []
	for particle_value in particles:
		var particle := particle_value as Dictionary
		var age: float = float(particle.get("age", 0.0)) + delta
		var life: float = float(particle.get("life", 0.0))
		if age >= life:
			continue
		var pos: Vector2 = _get_dict_vector2(particle, "pos", Vector2.ZERO)
		var vel: Vector2 = _get_dict_vector2(particle, "vel", Vector2.ZERO)
		vel.y += 48.0 * delta
		pos += vel * delta
		particle["age"] = age
		particle["pos"] = pos
		particle["vel"] = vel
		kept.append(particle)
	particles.assign(kept)


func _get_ghost_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for ghost_value in _ghosts:
		var ghost := ghost_value as Dictionary
		result.append(_get_dict_vector2(ghost, "pos", Vector2.ZERO))
	return result


func _get_ghost_target_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for ghost_value in _ghosts:
		var ghost := ghost_value as Dictionary
		result.append(_get_dict_vector2(ghost, "target_pos", Vector2.ZERO))
	return result


func _play_audio(registry: Object, method_name: String) -> void:
	var resolved_registry: Object = registry if registry != null else _last_audio_registry
	if resolved_registry == null:
		return
	var audio := _get_registry_instance(resolved_registry, "game_audio")
	if audio != null and audio.has_method(method_name):
		audio.call(method_name)


func _get_registry_instance(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	if registry.has_method("get_cached_instance"):
		var cached: Variant = registry.get_cached_instance(key)
		if typeof(cached) == TYPE_OBJECT and is_instance_valid(cached):
			return cached as Object
	if registry.has_method("get_instance"):
		var value: Variant = registry.get_instance(key)
		if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
			return value as Object
	return null


func _get_owner_vector2(owner: Object, key: String, fallback: Vector2) -> Vector2:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	if value is Vector2:
		return value
	return fallback


func _get_owner_float(owner: Object, key: String, fallback: float) -> float:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	if value == null:
		return fallback
	return float(value)


func _get_dict_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback

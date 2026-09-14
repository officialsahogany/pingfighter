extends RefCounted

# RS-1: player pass owns the swing; only the ball pass advances projectiles.
const WallLeap := preload("res://scripts/characters/viper_skill_wall_leap_runtime.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const SKILL_ID := "ricochet_slash"
const DOUBLE_TAP_MSEC := 250
const RETAP_IGNORE_MSEC := 200
const SWING_SECONDS := 0.4
const SLASH_FRAME_SECONDS := 0.032
const SLASH_FRAME_COUNT := 8
const SLASH_IMPACT_FRAME := 3
const RECOIL_SECONDS := 0.30
const RECOIL_DISTANCE := 96.0
const PROJECTILE_SPEED := 27.885
const PROJECTILE_RADIUS := 22.0
const CAPSULE_FRONT := 26.0
const CAPSULE_BACK := 80.0
const LIFE_FRAMES := 96.0
const BALL_HIT_COOLDOWN := 12.0
const EXIT_BALL_HIT_COOLDOWN := 4.0
const CARRY_FRAMES := 18.0
const PUSH_CONTACT_SLOP := 6.0
const PUSH_FRONT_COS := 0.3420201433 # cos(70 degrees)
const RELEASE_SPEED_CAP := 30.0
const BOSS_STUN_FRAMES := 27.0
const BOSS_KNOCKBACK_VEL := 25.2
const MAX_PROJECTILES := 2
const STEEL := Color(0.78, 0.86, 0.96)
const BLADE_TINT := Color(1.0, 0.34, 0.26)
const TRAIL_TINT := Color(1.0, 0.22, 0.18)

var state := "idle"
var swing_elapsed := 0.0
var facing := 1
var current_pos := Vector2.ZERO
var recoil_ratio := 0.0
var projectiles: Array[Dictionary] = []
var _spawned := false
var _last_tap_msec := -100000
var _last_tap_direction := 0
var _last_activation_msec := -100000
var _presentation: Object = WallLeap.new()
var _sparks: Array[Dictionary] = []
var _carry_release_pending := false
var _carry_release_velocity := Vector2.ZERO


func bind_prewarmed_assets(wall_leap: Object) -> void:
	# Share already prepared textures only. Never load or create hosts in a hot path.
	_presentation._blade_trail_texture = wall_leap._blade_trail_texture
	_presentation._blade_burst_texture = wall_leap._blade_burst_texture


func is_active() -> bool:
	return state == "swing"


func try_update_or_activate(runtime: Object, delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, input_state: Dictionary, now_msec: int) -> Dictionary:
	if is_ball_unavailable(runtime, config, deps):
		reset()
		return {}
	if is_active():
		_discard_input(runtime, input_state)
		return _update_swing(runtime, delta, special_gauge, config, deps, now_msec)
	if now_msec - _last_tap_msec > DOUBLE_TAP_MSEC:
		_last_tap_direction = 0
	if bool(input_state.get("left_pressed", false)) and bool(input_state.get("right_pressed", false)):
		_last_tap_direction = 0
		return {}
	var direction := -1 if bool(input_state.get("left_edge", false)) else (1 if bool(input_state.get("right_edge", false)) else 0)
	if direction == 0:
		return {}
	if not _can_enter(runtime, special_gauge, config, deps, now_msec) or now_msec - _last_activation_msec < RETAP_IGNORE_MSEC:
		_last_tap_direction = 0
		return {}
	var double_tap := direction == _last_tap_direction and now_msec >= _last_tap_msec and now_msec - _last_tap_msec <= DOUBLE_TAP_MSEC
	_last_tap_msec = now_msec
	_last_tap_direction = direction
	if not double_tap:
		return {}
	state = "swing"
	swing_elapsed = 0.0
	current_pos = player_pos
	facing = direction
	recoil_ratio = 0.0
	_spawned = false
	_last_activation_msec = now_msec
	_discard_input(runtime, input_state)
	return _handled_result(special_gauge, true)


func _can_enter(runtime: Object, gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> bool:
	var query: Object = runtime.visibility_query
	var skill_config: Object = query.get_viper_skill_config(deps)
	return (str(config.get("selected_character_type", "viper")) == "viper"
		and gauge >= query.get_skill_cost(skill_config, SKILL_ID)
		and query.is_skill_equipped(skill_config, SKILL_ID)
		and query.is_configured_skill_ready(SKILL_ID, deps, now_msec)
		and not query.is_control_locked(deps)
		and not query.is_round_waiting_for_serve(deps)
		and not bool(config.get("waiting_for_serve", false))
		and not query.is_dash_motion_busy(deps)
		and not runtime._has_viper_attack_motion_active()
		and runtime.chaos_state != "startup"
		and not runtime.wall_leap_state.is_active())


func _discard_input(runtime: Object, input_state: Dictionary) -> void:
	_last_tap_direction = 0
	runtime.command_tracker._discard_command_input(runtime,
		bool(input_state.get("down_pressed", false)), bool(input_state.get("up_pressed", false)),
		bool(input_state.get("left_pressed", false)), bool(input_state.get("right_pressed", false)))
	runtime._reset_ignition_aura_hold()
	runtime._reset_dive_hold()


func _update_swing(runtime: Object, delta: float, gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> Dictionary:
	swing_elapsed = minf(SWING_SECONDS, swing_elapsed + maxf(0.0, delta))
	if not _spawned and swing_elapsed >= SLASH_FRAME_SECONDS * SLASH_IMPACT_FRAME:
		_spawned = true
		var size := Vector2(float(config.get("paddle_width", config.get("player_paddle_width", 155.0))), float(config.get("paddle_height", 50.0)))
		var origin := current_pos + size * 0.5 + Vector2(52.0 * facing, -10.0)
		projectiles.append({"pos": origin, "vel": Vector2(facing * cos(deg_to_rad(40.0)), -sin(deg_to_rad(40.0))) * PROJECTILE_SPEED,
			"life_frames": LIFE_FRAMES, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
		if projectiles.size() > MAX_PROJECTILES:
			_queue_carry_release(projectiles.pop_front())
		_presentation._start_blade_burst(origin, facing)
		_presentation._play_slash_sound(deps)
		var skill_config: Object = runtime.visibility_query.get_viper_skill_config(deps)
		gauge = maxf(0.0, gauge - runtime.visibility_query.get_skill_cost(skill_config, SKILL_ID))
		runtime._trigger_configured_skill_cooldown(SKILL_ID, skill_config, deps, now_msec)
	# Exact integral of v0=2D/T with linear deceleration: independent of frame size.
	var ratio := clampf((swing_elapsed - SLASH_FRAME_SECONDS * SLASH_IMPACT_FRAME) / RECOIL_SECONDS, 0.0, 1.0)
	var next_recoil := 1.0 - (1.0 - ratio) * (1.0 - ratio)
	var paddle_width := float(config.get("paddle_width", config.get("player_paddle_width", 155.0)))
	current_pos.x = clampf(current_pos.x - facing * RECOIL_DISTANCE * (next_recoil - recoil_ratio), 0.0, maxf(0.0, float(config.get("width", 760.0)) - paddle_width))
	recoil_ratio = next_recoil
	if swing_elapsed >= SWING_SECONDS:
		state = "idle"
	# Keep the terminal frame handled so the jetpack resumes on the following frame.
	return _handled_result(gauge, false)


func _handled_result(gauge: float, activated: bool) -> Dictionary:
	return {"handled": true, "activated": activated, "skill_name": SKILL_ID,
		"player_pos": current_pos, "player_speed": 0.0, "special_gauge": gauge}


func apply_ball_motion(runtime: Object, fps_scale: float, scene: Dictionary, context: Dictionary, deps: Dictionary) -> Dictionary:
	if is_ball_unavailable(runtime, context, deps):
		reset()
		return consume_ball_release(runtime)
	var step := maxf(0.0, fps_scale)
	_presentation._update_presentation_effects(step / 60.0)
	for spark in _sparks:
		spark["frames"] = float(spark["frames"]) - step
	_sparks = _sparks.filter(func(spark: Dictionary) -> bool: return float(spark["frames"]) > 0.0)
	var result := consume_ball_release(runtime)
	# Reserve the ball for the whole pass, including its release frame. Array
	# order must not let a second projectile steal it from the existing carrier.
	var contact_reserved := has_carried_ball() or not result.is_empty()
	var width := float(context.get("width", 760.0))
	var ball_pos: Vector2 = context.get("ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = context.get("ball_vel", Vector2.ZERO)
	var previous_ball_pos: Vector2 = context.get("previous_ball_pos", ball_pos - ball_vel * step)
	var ball_radius := float(context.get("ball_size", 28.6)) * 0.5
	var boss_rect := Rect2(context.get("boss_pos", Vector2.ZERO), context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0)))))
	for projectile in projectiles:
		var pos: Vector2 = projectile["pos"]
		var contact_pos := pos
		var velocity: Vector2 = projectile["vel"]
		var previous_direction := velocity.normalized()
		var trail: Array = projectile["trail"]
		trail.append(pos)
		if trail.size() > 10:
			trail.pop_front()
		pos += velocity * step
		projectile["life_frames"] = float(projectile["life_frames"]) - step
		projectile["ball_hit_cooldown"] = maxf(0.0, float(projectile["ball_hit_cooldown"]) - step)
		var bounced := false
		var bounce_pos := pos
		if pos.x <= 8.0:
			if not is_zero_approx(pos.x - contact_pos.x):
				bounce_pos = contact_pos.lerp(pos, clampf((8.0 - contact_pos.x) / (pos.x - contact_pos.x), 0.0, 1.0))
			bounce_pos.x = 8.0
			pos.x = 8.0
			velocity.x = absf(velocity.x)
			bounced = true
		elif pos.x >= width - 8.0:
			if not is_zero_approx(pos.x - contact_pos.x):
				bounce_pos = contact_pos.lerp(pos, clampf((width - 8.0 - contact_pos.x) / (pos.x - contact_pos.x), 0.0, 1.0))
			bounce_pos.x = width - 8.0
			pos.x = width - 8.0
			velocity.x = -absf(velocity.x)
			bounced = true
		projectile["pos"] = pos
		projectile["vel"] = velocity
		projectile["prev_pos"] = contact_pos
		var direction := velocity.normalized()
		if bounced:
			_sparks.append({"pos": pos, "frames": 8.0})
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_wall_hit"):
				audio.play_wall_hit(PROJECTILE_SPEED, pos.x)
		if float(projectile["life_frames"]) <= 0.0 or pos.y < -40.0:
			_queue_carry_release(projectile)
			result.merge(consume_ball_release(runtime), true)
			continue
		var just_captured := false
		var contact_kind := 0
		if not contact_reserved and bool(context.get("ball_active", false)) and float(projectile["ball_hit_cooldown"]) <= 0.0:
			contact_kind = _capsule_ball_contact(contact_pos, pos, previous_direction, direction, bounce_pos, bounced, previous_ball_pos, ball_pos, PROJECTILE_RADIUS + ball_radius)
		if contact_kind > 0:
			projectile["carrying"] = true
			projectile["ball_contact_kind"] = contact_kind
			projectile["carry_frames_left"] = CARRY_FRAMES
			just_captured = true
			contact_reserved = true
			runtime.blade_hit_speed_cap_active = RELEASE_SPEED_CAP
			result["ball_impact_boost"] = 1.0
			result["player_collision_cooldown"] = maxf(6.0, float(scene.get("player_collision_cooldown", 0.0)))
			projectile["ball_hit_cooldown"] = BALL_HIT_COOLDOWN
			var intensity: Object = deps.get("ball_intensity", null)
			if intensity != null and intensity.has_method("register_hit"):
				intensity.register_hit("player")
			if not bool(projectile["gauge_awarded"]):
				projectile["gauge_awarded"] = true
				var gauge_context := context.duplicate()
				gauge_context.merge(result, true)
				result.merge(runtime.runtime_action_router.award_special_gauge(deps, 30.0, gauge_context), true)
		if not bool(projectile["boss_hit"]) and _capsule_boss_contact(contact_pos, pos, previous_direction, direction, bounce_pos, bounced, boss_rect):
			projectile["boss_hit"] = true
			var status: Object = deps.get("status_effect_state", null)
			if status != null and status.has_method("apply_status"):
				status.apply_status("boss", "stun", BOSS_STUN_FRAMES, {"knockback_vel": signf(velocity.x) * BOSS_KNOCKBACK_VEL, "knockback_frames": 18.0,
					"knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, SKILL_ID)
			runtime.runtime_action_router.trigger_feedback(deps, 0.20, 6.0)
			_presentation._start_blast_vfx(pos, pos, true)
		if bool(projectile.get("carrying", false)):
			if not just_captured:
				projectile["carry_frames_left"] = maxf(0.0, float(projectile["carry_frames_left"]) - step)
			# The ball has not taken its normal step yet. Resolve contact against
			# the projectile's same-time position, then let both advance once.
			# Resolving against its advanced position adds a second full step of
			# separation (R+r+speed) and cannot sustain a frontal push.
			var closest := _segment_closest_point(contact_pos - direction * CAPSULE_BACK, contact_pos + direction * CAPSULE_FRONT, ball_pos)
			var separation := ball_pos - closest
			var distance := separation.length()
			var normal := separation / distance if distance > 0.0001 else direction
			var tangent := normal.orthogonal()
			var normal_speed := maxf(ball_vel.dot(normal), velocity.dot(normal))
			var tangent_speed := ball_vel.dot(tangent)
			var pushed_velocity := normal * normal_speed + tangent * tangent_speed
			var contact_radius := PROJECTILE_RADIUS + ball_radius
			var pushed_pos := ball_pos + normal * maxf(0.0, contact_radius - distance)
			var ball_extent := Vector2.ONE * ball_radius
			var touches_boss := Rect2(ball_pos - ball_extent, ball_extent * 2.0).intersects(boss_rect)
			touches_boss = touches_boss or Rect2(pushed_pos + pushed_velocity * step - ball_extent, ball_extent * 2.0).intersects(boss_rect)
			if float(projectile["carry_frames_left"]) <= 0.0 or bool(projectile["boss_hit"]) or touches_boss:
				_queue_carry_release(projectile)
				result.merge(consume_ball_release(runtime), true)
			elif normal.dot(direction) < PUSH_FRONT_COS or distance > contact_radius + PUSH_CONTACT_SLOP:
				# Sliding off the front is a free exit: keep the ball's own velocity.
				_end_push_contact(projectile)
			else:
				result["ball_pos"] = pushed_pos
				result["ball_vel"] = pushed_velocity
				result["ball_impact_boost"] = 1.0
	projectiles = projectiles.filter(func(projectile: Dictionary) -> bool:
		return float(projectile["life_frames"]) > 0.0 and (projectile["pos"] as Vector2).y >= -40.0 and not bool(projectile["boss_hit"]))
	return result


func _capsule_ball_contact(previous_pos: Vector2, pos: Vector2, previous_direction: Vector2, direction: Vector2, bounce_pos: Vector2, bounced: bool, previous_ball: Vector2, ball: Vector2, radius: float) -> int:
	var front := pos + direction * CAPSULE_FRONT
	var previous_front := previous_pos + previous_direction * CAPSULE_FRONT
	var radius_squared := radius * radius
	if ball.distance_squared_to(_segment_closest_point(pos - direction * CAPSULE_BACK, front, ball)) <= radius_squared:
		return 1 # Current capsule.
	if previous_ball.distance_squared_to(_segment_closest_point(previous_pos - previous_direction * CAPSULE_BACK, previous_front, previous_ball)) <= radius_squared:
		return 2 # Previous capsule and previous ball, on the same clock.
	if bounced:
		# Do not bridge the rotating front tips or use the overshot wall position.
		if _segment_distance_squared(previous_front, bounce_pos + previous_direction * CAPSULE_FRONT, previous_ball, ball) <= radius_squared:
			return 3
		return 3 if _segment_distance_squared(bounce_pos + direction * CAPSULE_FRONT, front, previous_ball, ball) <= radius_squared else 0
	return 3 if _segment_distance_squared(previous_front, front, previous_ball, ball) <= radius_squared else 0


func _capsule_boss_contact(previous_pos: Vector2, pos: Vector2, previous_direction: Vector2, direction: Vector2, bounce_pos: Vector2, bounced: bool, rect: Rect2) -> bool:
	var front := pos + direction * CAPSULE_FRONT
	var previous_front := previous_pos + previous_direction * CAPSULE_FRONT
	if _segment_near_rect(pos - direction * CAPSULE_BACK, front, rect, PROJECTILE_RADIUS) or _segment_near_rect(previous_pos - previous_direction * CAPSULE_BACK, previous_front, rect, PROJECTILE_RADIUS):
		return true
	if bounced:
		return _segment_near_rect(previous_front, bounce_pos + previous_direction * CAPSULE_FRONT, rect, PROJECTILE_RADIUS) or _segment_near_rect(bounce_pos + direction * CAPSULE_FRONT, front, rect, PROJECTILE_RADIUS)
	return _segment_near_rect(previous_front, front, rect, PROJECTILE_RADIUS)


func _segment_closest_point(from: Vector2, to: Vector2, point: Vector2) -> Vector2:
	var axis := to - from
	var length_squared := axis.length_squared()
	if length_squared <= 0.000001:
		return from
	return from + axis * clampf((point - from).dot(axis) / length_squared, 0.0, 1.0)


func _segment_distance_squared(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	return minf(minf(a.distance_squared_to(_segment_closest_point(c, d, a)), b.distance_squared_to(_segment_closest_point(c, d, b))), minf(c.distance_squared_to(_segment_closest_point(a, b, c)), d.distance_squared_to(_segment_closest_point(a, b, d))))


func _segment_near_rect(from: Vector2, to: Vector2, rect: Rect2, radius: float) -> bool:
	if rect.has_point(from) or rect.has_point(to):
		return true
	var top_left := rect.position
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_right := rect.end
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	var nearest := minf(minf(_segment_distance_squared(from, to, top_left, top_right), _segment_distance_squared(from, to, top_right, bottom_right)), minf(_segment_distance_squared(from, to, bottom_right, bottom_left), _segment_distance_squared(from, to, bottom_left, top_left)))
	return nearest <= radius * radius


func has_carried_ball() -> bool:
	for projectile in projectiles:
		if bool(projectile.get("carrying", false)):
			return true
	return false


func is_ball_unavailable(runtime: Object, context: Dictionary, deps: Dictionary) -> bool:
	if runtime.chaos_state == "blackhole" or runtime.chaos_ball_motion_owned or runtime.chaos_release_pending:
		return true
	return runtime.wall_leap_state.is_ball_unavailable(context, deps)


func _queue_carry_release(projectile: Dictionary) -> void:
	if not bool(projectile.get("carrying", false)):
		return
	_end_push_contact(projectile)
	_carry_release_pending = true
	_carry_release_velocity = projectile["vel"]


func _end_push_contact(projectile: Dictionary) -> void:
	projectile["carrying"] = false
	projectile["carry_frames_left"] = 0.0
	projectile["ball_hit_cooldown"] = EXIT_BALL_HIT_COOLDOWN


func consume_ball_release(runtime: Object) -> Dictionary:
	if not _carry_release_pending:
		return {}
	var velocity := _carry_release_velocity
	_carry_release_pending = false
	_carry_release_velocity = Vector2.ZERO
	# Chaos owns the later motion lane. Discard any old push release that could
	# overwrite its orbit or a later serve.
	if runtime.chaos_state == "blackhole" or runtime.chaos_ball_motion_owned or runtime.chaos_release_pending:
		return {}
	runtime.blade_hit_speed_cap_active = RELEASE_SPEED_CAP
	return {"ball_vel": velocity.normalized() * minf(velocity.length(), RELEASE_SPEED_CAP),
		"ball_impact_boost": 1.0}


func has_visible_effects() -> bool:
	return is_active() or not projectiles.is_empty() or _presentation.has_visible_effects() or not _sparks.is_empty()


func needs_ball_motion_update() -> bool:
	return _carry_release_pending or not projectiles.is_empty() or _presentation.has_visible_effects() or not _sparks.is_empty()


func get_snapshot() -> Dictionary:
	var entries: Array[Dictionary] = []
	for projectile in projectiles:
		entries.append({"pos": projectile["pos"], "vel": projectile["vel"], "life_ratio": clampf(float(projectile["life_frames"]) / LIFE_FRAMES, 0.0, 1.0)})
	return {"ricochet_slash_state": state, "ricochet_slash_projectiles": entries,
		"ricochet_slash_swing_elapsed": swing_elapsed, "ricochet_slash_facing": facing,
		"ricochet_slash_recoil_ratio": recoil_ratio, "ricochet_slash_current_pos": current_pos}


func get_actor_draw_context() -> Dictionary:
	var context := get_snapshot()
	if is_active() and swing_elapsed < SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT:
		context.merge({"player_hit_active": true, "player_hit_center": false, "player_hit_side": facing,
			"player_hit_frame": mini(7, int(swing_elapsed / SLASH_FRAME_SECONDS)), "player_hit_frame_count": SLASH_FRAME_COUNT,
			"player_hit_timer": SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT - swing_elapsed,
			"player_hit_anim_duration": SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT,
			"player_hit_effective_anim_duration": SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT,
			"player_hit_lunge_x": 0.0, "player_hit_lunge_y": 0.0, "player_hit_scale_x": 0.0, "player_hit_scale_y": 0.0}, true)
	return context


func draw_effects(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO, _node_fx_layout: Dictionary = {}) -> void:
	_presentation._draw_blast_vfx_fallback(canvas, shake_offset)
	var texture: Texture2D = _presentation._blade_trail_texture
	for projectile in projectiles:
		var trail: Array = projectile["trail"]
		for index in range(1, trail.size()):
			canvas.draw_line(trail[index - 1] + shake_offset, trail[index] + shake_offset, Color(TRAIL_TINT, float(index) / 10.0 * 0.5), 5.0, true)
		if texture == null:
			continue
		var center: Vector2 = projectile["pos"] + shake_offset
		var along: Vector2 = (projectile["vel"] as Vector2).normalized()
		var across := along.orthogonal()
		var points := PackedVector2Array([center - along * 122.0 - across * 32.0, center + along * 26.0 - across * 32.0,
			center + along * 26.0 + across * 32.0, center - along * 122.0 + across * 32.0])
		var source: Rect2 = WallLeap.BLADE_TRAIL_SOURCE_RECT
		var uv0 := source.position / texture.get_size()
		var uv1 := source.end / texture.get_size()
		canvas.draw_primitive(points, PackedColorArray([BLADE_TINT]), PackedVector2Array([uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]), texture)
	if _presentation.blade_burst_active and _presentation._blade_burst_texture != null:
		var ratio := clampf(float(_presentation.blade_burst_elapsed_seconds) / WallLeap.BLADE_BURST_SECONDS, 0.0, 1.0)
		var size: Vector2 = WallLeap.BLADE_BURST_DRAW_SIZE * lerpf(0.9, 1.4, ratio)
		_presentation._draw_directional_texture_region(canvas, _presentation._blade_burst_texture, WallLeap.BLADE_BURST_SOURCE_RECT,
			Rect2(_presentation.blade_burst_pos + shake_offset - size * 0.5, size), _presentation.blade_burst_direction, Color(BLADE_TINT, 1.0 - ratio))
	for spark in _sparks:
		ImpactFlareTextureCache.draw_sparkle(canvas, spark["pos"] + shake_offset, 26.0, BLADE_TINT, float(spark["frames"]) / 8.0)


func reset(preserve_ball_release: bool = true) -> void:
	if preserve_ball_release:
		for projectile in projectiles:
			_queue_carry_release(projectile)
	else:
		# Never retain an old launch velocity that could overwrite a new round.
		_carry_release_pending = false
		_carry_release_velocity = Vector2.ZERO
	state = "idle"
	swing_elapsed = 0.0
	recoil_ratio = 0.0
	current_pos = Vector2.ZERO
	_spawned = false
	_last_tap_msec = -100000
	_last_tap_direction = 0
	_last_activation_msec = -100000
	projectiles.clear()
	_sparks.clear()
	_presentation.reset()

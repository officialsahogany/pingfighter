extends RefCounted

# RS-1: player pass owns the swing; only the ball pass advances projectiles.
const WallLeap := preload("res://scripts/characters/viper_skill_wall_leap_runtime.gd")
const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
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
const PROJECTILE_SPEED := 25.35
const PROJECTILE_RADIUS := 14.0
const LIFE_FRAMES := 96.0
const BALL_HIT_COOLDOWN := 12.0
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


func bind_prewarmed_assets(wall_leap: Object) -> void:
	# Share already prepared textures only. Never load or create hosts in a hot path.
	_presentation._blade_trail_texture = wall_leap._blade_trail_texture
	_presentation._blade_burst_texture = wall_leap._blade_burst_texture


func is_active() -> bool:
	return state == "swing"


func try_update_or_activate(runtime: Object, delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, input_state: Dictionary, now_msec: int) -> Dictionary:
	if runtime.wall_leap_state.is_ball_unavailable(config, deps):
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
			projectiles.pop_front()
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
	if runtime.wall_leap_state.is_ball_unavailable(context, deps):
		reset()
		return {}
	var step := maxf(0.0, fps_scale)
	_presentation._update_presentation_effects(step / 60.0)
	for spark in _sparks:
		spark["frames"] = float(spark["frames"]) - step
	_sparks = _sparks.filter(func(spark: Dictionary) -> bool: return float(spark["frames"]) > 0.0)
	var result: Dictionary = {}
	var width := float(context.get("width", 760.0))
	var ball_pos: Vector2 = context.get("ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = context.get("ball_vel", Vector2.ZERO)
	var ball_radius := float(context.get("ball_size", 28.6)) * 0.5
	var boss_rect := Rect2(context.get("boss_pos", Vector2.ZERO), context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0)))))
	for projectile in projectiles:
		var pos: Vector2 = projectile["pos"]
		var velocity: Vector2 = projectile["vel"]
		var trail: Array = projectile["trail"]
		trail.append(pos)
		if trail.size() > 10:
			trail.pop_front()
		pos += velocity * step
		projectile["life_frames"] = float(projectile["life_frames"]) - step
		projectile["ball_hit_cooldown"] = maxf(0.0, float(projectile["ball_hit_cooldown"]) - step)
		var bounced := false
		if pos.x <= 8.0:
			pos.x = 8.0
			velocity.x = absf(velocity.x)
			bounced = true
		elif pos.x >= width - 8.0:
			pos.x = width - 8.0
			velocity.x = -absf(velocity.x)
			bounced = true
		projectile["pos"] = pos
		projectile["vel"] = velocity
		if bounced:
			_sparks.append({"pos": pos, "frames": 8.0})
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_wall_hit"):
				audio.play_wall_hit(PROJECTILE_SPEED, pos.x)
		if float(projectile["life_frames"]) <= 0.0 or pos.y < -40.0:
			continue
		if bool(context.get("ball_active", false)) and float(projectile["ball_hit_cooldown"]) <= 0.0 and pos.distance_to(ball_pos) <= PROJECTILE_RADIUS + ball_radius:
			ball_vel = velocity.normalized() * maxf(ball_vel.length() * 1.05, BallSpeedPolicy.BALL_BASE_SPEED * 1.10)
			result["ball_vel"] = ball_vel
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
		if not bool(projectile["boss_hit"]) and Rect2(pos - Vector2.ONE * PROJECTILE_RADIUS, Vector2.ONE * PROJECTILE_RADIUS * 2.0).intersects(boss_rect):
			projectile["boss_hit"] = true
			var status: Object = deps.get("status_effect_state", null)
			if status != null and status.has_method("apply_status"):
				status.apply_status("boss", "stun", 18.0, {"knockback_vel": signf(velocity.x) * 12.0, "knockback_frames": 18.0,
					"knockback_decay_per_frame": 0.92, "knockback_stop_threshold": 0.3, "knockback_active": true, "cleansable": true}, SKILL_ID)
			runtime.runtime_action_router.trigger_feedback(deps, 0.20, 6.0)
			_presentation._start_blast_vfx(pos, pos, true)
	projectiles = projectiles.filter(func(projectile: Dictionary) -> bool:
		return float(projectile["life_frames"]) > 0.0 and (projectile["pos"] as Vector2).y >= -40.0 and not bool(projectile["boss_hit"]))
	return result


func has_visible_effects() -> bool:
	return is_active() or not projectiles.is_empty() or _presentation.has_visible_effects() or not _sparks.is_empty()


func needs_ball_motion_update() -> bool:
	return not projectiles.is_empty() or _presentation.has_visible_effects() or not _sparks.is_empty()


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


func reset() -> void:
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

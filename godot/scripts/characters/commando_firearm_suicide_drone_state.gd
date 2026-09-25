extends RefCounted

const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const CommandoFirearmAudioDispatcher := preload("res://scripts/characters/commando_firearm_audio_dispatcher.gd")
const CommandoFirearmCooldownState := preload("res://scripts/characters/commando_firearm_cooldown_state.gd")
const CommandoFirearmFireSheetResolver := preload("res://scripts/characters/commando_firearm_fire_sheet_resolver.gd")
const CommandoFirearmHitFeedbackDispatcher := preload("res://scripts/characters/commando_firearm_hit_feedback_dispatcher.gd")
const CommandoFirearmHitGeometry := preload("res://scripts/characters/commando_firearm_hit_geometry.gd")
const CommandoFirearmImpactFlashResolver := preload("res://scripts/characters/commando_firearm_impact_flash_resolver.gd")
const CommandoFirearmInputResolver := preload("res://scripts/characters/commando_firearm_input_resolver.gd")
const CommandoFirearmMuzzleFlashResolver := preload("res://scripts/characters/commando_firearm_muzzle_flash_resolver.gd")
const CommandoFirearmOriginGeometry := preload("res://scripts/characters/commando_firearm_origin_geometry.gd")
const CommandoFirearmProfileResolver := preload("res://scripts/characters/commando_firearm_profile_resolver.gd")
const CommandoFirearmProjectileSpawnState := preload("res://scripts/characters/commando_firearm_projectile_spawn_state.gd")
const CommandoFirearmSuicideDroneBallBoostResolver := preload("res://scripts/characters/commando_firearm_suicide_drone_ball_boost_resolver.gd")
const CommandoFirearmSuicideDroneGeometry := preload("res://scripts/characters/commando_firearm_suicide_drone_geometry.gd")
const CommandoFirearmValueUtils := preload("res://scripts/characters/commando_firearm_value_utils.gd")

# 현장 불새(배치 5 시트) 표현 전용 상태. 판정·이동에는 쓰지 않는다.
const FIELD_FACING_SPEED_THRESHOLD := 0.8
const FIELD_FLAP_FRAME_COUNT := 16
const FIELD_FLAP_FRAMES_PER_STEP := 14.0 / 60.0
const FIELD_FLAP_SPEED_BOOST := 0.6
# 화조뢰가 터진 뒤 남기는 화염 장판은 화염병 지대를 빌려 쓰되 지속시간만 절반(사용자 2026-09-24 "50% 감소").
const FIRE_ZONE_DURATION_SCALE := 0.5


static func append_spawn_effects(
	projectiles: Array,
	muzzle_flashes: Array,
	config: Dictionary,
	profile: Dictionary,
	shot_id: int,
	field_width: float,
	field_height: float,
	drone_size: Vector2,
	default_max_speed: float,
	default_acceleration: float,
	default_life_frames: float,
	grace_frames: float,
	rotor_base_speed: float,
	projectile_limit: int,
	flash_limit: int
) -> Dictionary:
	var origin: Vector2 = CommandoFirearmSuicideDroneGeometry.get_spawn_pos(
		config,
		field_width,
		field_height,
		drone_size
	)
	var projectile: Dictionary = build_projectile(
		profile,
		origin,
		CommandoFirearmOriginGeometry.get_boss_target_pos(config, field_width),
		shot_id,
		CommandoFirearmSuicideDroneGeometry.get_player_lock_pos(config, field_width, field_height),
		drone_size,
		default_max_speed,
		default_acceleration,
		default_life_frames,
		grace_frames,
		rotor_base_speed
	)
	CommandoFirearmValueUtils.append_limited(projectiles, projectile, projectile_limit)
	CommandoFirearmValueUtils.append_limited(
		muzzle_flashes,
		CommandoFirearmMuzzleFlashResolver.build_flash(origin, Vector2.UP, profile, "suicide_drone"),
		flash_limit
	)
	return projectile


static func update_runtime_input(
	runtime_owner: Object,
	input_snapshot: Dictionary,
	special_gauge: float,
	config: Dictionary,
	deps: Dictionary,
	current_weapon: Dictionary,
	now_msec: int,
	options: Dictionary
) -> Dictionary:
	var action_pressed: bool = bool(input_snapshot.get("action_pressed", false))
	if not action_pressed:
		return {}
	if not CommandoFirearmInputResolver.input_action_just_pressed(input_snapshot):
		return {}
	if bool(input_snapshot.get("down_pressed", false)):
		return {}
	var weapon_controller: Object = deps.get("commando_weapon_controller", null)
	if CommandoFirearmInputResolver.is_fire_suppressed_after_switch(
		weapon_controller,
		now_msec,
		int(options.get("switch_fire_suppress_msec", 0))
	):
		return {}
	var cooldown_frames: float = float(runtime_owner.get("suicide_drone_cooldown_frames"))
	if cooldown_frames > 0.0:
		return build_fire_failed_result(special_gauge, "suicide_drone_cooldown", cooldown_frames)
	var projectiles: Array = CommandoFirearmValueUtils.get_array(runtime_owner.get("projectiles"))
	if has_active_projectile(projectiles):
		return build_fire_failed_result(special_gauge, "suicide_drone_active", cooldown_frames)
	if not CommandoFirearmCooldownState.is_ready("suicide_drone", now_msec, deps):
		return build_fire_failed_result(special_gauge, "configured_cooldown", cooldown_frames)
	var ammo_current: int = int(current_weapon.get("ammo_current", 0))
	if ammo_current <= 0 or not bool(current_weapon.get("can_fire", true)):
		return build_fire_failed_result(special_gauge, "suicide_drone_empty", cooldown_frames)
	if weapon_controller != null and weapon_controller.has_method("consume_current_weapon_ammo"):
		if not bool(weapon_controller.consume_current_weapon_ammo(1)):
			return build_fire_failed_result(special_gauge, "suicide_drone_ammo_unavailable", cooldown_frames)

	runtime_owner.set("last_fire_msec", now_msec)
	runtime_owner.set("suicide_drone_last_action_pressed", action_pressed)
	_apply_runtime_fire_sheet_state(runtime_owner, options)
	var muzzle_flashes: Array = CommandoFirearmValueUtils.get_array(runtime_owner.get("muzzle_flashes"))
	var profile: Dictionary = CommandoFirearmProfileResolver.get_weapon_profile(
		"suicide_drone",
		CommandoFirearmValueUtils.get_dict(options.get("weapon_profiles", {})),
		CommandoFirearmValueUtils.get_dict(options.get("weapon_profile_overrides", {}))
	)
	append_spawn_effects(
		projectiles,
		muzzle_flashes,
		config,
		profile,
		CommandoFirearmProjectileSpawnState.claim_next_shot_id(runtime_owner),
		float(options.get("field_width", 760.0)),
		float(options.get("field_height", 750.0)),
		CommandoFirearmValueUtils.get_vector2(options.get("suicide_drone_size", Vector2(48.0, 48.0)), Vector2(48.0, 48.0)),
		float(options.get("suicide_drone_max_speed", 14.0)),
		float(options.get("suicide_drone_accel", 1.2)),
		float(options.get("suicide_drone_life_frames", 3600.0)),
		float(options.get("suicide_drone_grace_frames", 6.0)),
		float(options.get("suicide_drone_rotor_base_speed", 18.0)),
		int(options.get("projectile_limit", 36)),
		int(options.get("flash_limit", 24))
	)
	runtime_owner.set("projectiles", projectiles)
	runtime_owner.set("muzzle_flashes", muzzle_flashes)
	CommandoFirearmAudioDispatcher.play_fire_audio("suicide_drone", deps)
	CommandoFirearmCooldownState.trigger_configured_cooldown("suicide_drone", now_msec, deps)
	var updated_weapon: Dictionary = current_weapon
	if weapon_controller != null and weapon_controller.has_method("get_current_weapon_data"):
		updated_weapon = weapon_controller.get_current_weapon_data()
	return build_fire_result(
		updated_weapon,
		ammo_current,
		int(options.get("suicide_drone_ammo_max", 0)),
		float(options.get("suicide_drone_grace_frames", 0.0)),
		special_gauge
	)


static func update_runtime_active_input(
	runtime_owner: Object,
	input_snapshot: Dictionary,
	special_gauge: float,
	config: Dictionary,
	deps: Dictionary,
	options: Dictionary
) -> Dictionary:
	if runtime_owner == null:
		return {}
	var projectiles: Array = CommandoFirearmValueUtils.get_array(runtime_owner.get("projectiles"))
	var index: int = get_active_projectile_index(projectiles)
	if index < 0:
		return {}
	var projectile: Dictionary = CommandoFirearmValueUtils.get_dict(projectiles[index])
	var input_vector: Vector2 = CommandoFirearmInputResolver.get_suicide_drone_input_vector(input_snapshot)
	var next_projectile: Dictionary = apply_input(
		projectile,
		input_vector,
		float(options.get("suicide_drone_accel", 1.2)),
		float(options.get("suicide_drone_max_speed", 14.0)),
		float(options.get("suicide_drone_rotor_base_speed", 18.0)),
		float(options.get("suicide_drone_rotor_speed_scale", 2.0))
	)
	projectiles[index] = next_projectile
	runtime_owner.set("projectiles", projectiles)
	var action_pressed: bool = bool(input_snapshot.get("action_pressed", false))
	var action_just_pressed: bool = bool(input_snapshot.get(
		"action_just_pressed",
		action_pressed and not bool(runtime_owner.get("suicide_drone_last_action_pressed"))
	))
	runtime_owner.set("suicide_drone_last_action_pressed", action_pressed)
	if float(next_projectile.get("grace_timer_frames", 0.0)) <= 0.0 and action_just_pressed:
		var impact_flashes: Array = CommandoFirearmValueUtils.get_array(runtime_owner.get("impact_flashes"))
		var detonate_result: Dictionary = detonate_runtime_projectile_at_index(
			projectiles,
			index,
			impact_flashes,
			runtime_owner,
			next_projectile,
			"manual",
			config,
			deps,
			CommandoFirearmValueUtils.get_dict(options.get("weapon_profiles", {})),
			CommandoFirearmValueUtils.get_dict(options.get("weapon_profile_overrides", {})),
			CommandoFirearmValueUtils.get_dict(options.get("weapon_hit_feedback", {})),
			CommandoFirearmValueUtils.get_dict(options.get("hit_feedback_profile_overrides", {})),
			str(options.get("base_weapon_id", "pistol")),
			float(options.get("field_width", 760.0)),
			float(options.get("suicide_drone_cooldown_frames", 90.0)),
			float(options.get("suicide_drone_ball_speed_multiplier", 3.0)),
			float(options.get("suicide_drone_ball_fan_degrees", 25.0)),
			float(options.get("grenade_explosion_duration_frames", 24.0)),
			int(options.get("flash_limit", 24))
		)
		runtime_owner.set("projectiles", projectiles)
		runtime_owner.set("impact_flashes", impact_flashes)
		detonate_result["special_gauge"] = special_gauge
		return detonate_result
	return build_active_input_result(next_projectile, special_gauge)


static func build_projectile(
	profile: Dictionary,
	origin: Vector2,
	target: Vector2,
	shot_id: int,
	player_lock_pos: Vector2,
	drone_size: Vector2,
	default_max_speed: float,
	default_acceleration: float,
	default_life_frames: float,
	grace_frames: float,
	rotor_base_speed: float
) -> Dictionary:
	var life_frames: float = float(profile.get("life_frames", default_life_frames))
	return {
		"id": shot_id,
		"weapon_id": "suicide_drone",
		"kind": "drone",
		"manual_control": true,
		"pos": origin,
		"prev_pos": origin,
		"target": target,
		"velocity": Vector2.ZERO,
		"speed": 0.0,
		"max_speed": float(profile.get("max_speed", default_max_speed)),
		"acceleration": float(profile.get("acceleration", default_acceleration)),
		"radius": float(profile.get("radius", 24.0)),
		"size": drone_size,
		"trail": float(profile.get("trail", 26.0)),
		"life_frames": life_frames,
		"max_life_frames": life_frames,
		"grace_timer_frames": grace_frames,
		"rotor_angle": 0.0,
		"rotor_speed": rotor_base_speed,
		"facing": -1.0 if target.x < origin.x else 1.0,
		"flap_phase": 0.0,
		"impact_radius": float(profile.get("impact_radius", 40.0)),
		"explosion_radius": float(profile.get("explosion_radius", 150.0)),
		"color": profile.get("color", Color(1.0, 0.42, 0.18)),
		"secondary": profile.get("secondary", Color(0.45, 0.86, 1.0)),
		"player_lock_pos": player_lock_pos,
	}


static func apply_input(
	projectile: Dictionary,
	input_vector: Vector2,
	default_acceleration: float,
	default_max_speed: float,
	rotor_base_speed: float,
	rotor_speed_scale: float
) -> Dictionary:
	var next_projectile: Dictionary = projectile.duplicate(true)
	var velocity: Vector2 = CommandoFirearmValueUtils.get_vector2(
		next_projectile.get("velocity", Vector2.ZERO),
		Vector2.ZERO
	)
	if input_vector.length_squared() <= 0.001:
		velocity *= 0.90
		if abs(velocity.x) < 0.05:
			velocity.x = 0.0
		if abs(velocity.y) < 0.05:
			velocity.y = 0.0
	else:
		velocity += input_vector * float(next_projectile.get("acceleration", default_acceleration))
		var max_speed: float = max(1.0, float(next_projectile.get("max_speed", default_max_speed)))
		if velocity.length() > max_speed:
			velocity = velocity.normalized() * max_speed
	next_projectile["velocity"] = velocity
	next_projectile["speed"] = velocity.length()
	next_projectile["rotor_speed"] = rotor_base_speed + min(20.0, velocity.length() * rotor_speed_scale)
	# 불새는 가로 속도가 분명할 때만 돌아서고, 멈춰 떠 있는 동안에는 마지막 방향을 본다.
	if velocity.x > FIELD_FACING_SPEED_THRESHOLD:
		next_projectile["facing"] = 1.0
	elif velocity.x < -FIELD_FACING_SPEED_THRESHOLD:
		next_projectile["facing"] = -1.0
	return next_projectile


static func advance_active_projectile(
	projectile: Dictionary,
	fps_scale: float,
	field_size: Vector2,
	default_size: Vector2,
	rotor_base_speed: float
) -> Dictionary:
	var step: float = max(0.0, fps_scale)
	var next_projectile: Dictionary = projectile.duplicate(true)
	next_projectile["grace_timer_frames"] = max(0.0, float(next_projectile.get("grace_timer_frames", 0.0)) - step)
	next_projectile["rotor_angle"] = fmod(
		float(next_projectile.get("rotor_angle", 0.0)) + float(next_projectile.get("rotor_speed", rotor_base_speed)) * step,
		360.0
	)
	var speed_ratio: float = clampf(
		float(next_projectile.get("speed", 0.0)) / maxf(1.0, float(next_projectile.get("max_speed", 1.0))),
		0.0,
		1.0
	)
	next_projectile["flap_phase"] = fmod(
		float(next_projectile.get("flap_phase", 0.0)) + FIELD_FLAP_FRAMES_PER_STEP * (1.0 + FIELD_FLAP_SPEED_BOOST * speed_ratio) * step,
		float(FIELD_FLAP_FRAME_COUNT)
	)
	return clamp_projectile(next_projectile, field_size, default_size)


static func resolve_runtime_collision(
	projectile: Dictionary,
	fps_scale: float,
	context: Dictionary,
	field_size: Vector2,
	default_size: Vector2,
	rotor_base_speed: float,
	field_width: float
) -> Dictionary:
	if not bool(projectile.get("manual_control", false)):
		return {}
	var next_projectile: Dictionary = advance_active_projectile(
		projectile,
		max(0.0, fps_scale),
		field_size,
		default_size,
		rotor_base_speed
	)
	var reason: String = ""
	if float(next_projectile.get("grace_timer_frames", 0.0)) <= 0.0:
		if CommandoFirearmSuicideDroneGeometry.hits_ball(next_projectile, context, default_size):
			reason = "ball_hit"
		elif CommandoFirearmSuicideDroneGeometry.hits_boss_rect(
			next_projectile,
			CommandoFirearmHitGeometry.get_boss_rect(context, field_width),
			default_size
		):
			reason = "boss_hit"
		elif CommandoFirearmSuicideDroneGeometry.hits_top_wall(next_projectile, default_size):
			reason = "boss_back_wall"
		elif float(next_projectile.get("life_frames", 0.0)) <= 0.0:
			reason = "expired"
	return {
		"projectile": next_projectile,
		"reason": reason,
	}


static func resolve_runtime_collision_at_index(
	projectiles: Array,
	index: int,
	impact_flashes: Array,
	runtime_owner: Object,
	projectile: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	fps_scale: float,
	field_size: Vector2,
	default_size: Vector2,
	rotor_base_speed: float,
	field_width: float,
	weapon_profiles: Dictionary,
	weapon_profile_overrides: Dictionary,
	weapon_hit_feedback: Dictionary,
	hit_feedback_profile_overrides: Dictionary,
	base_weapon_id: String,
	cooldown_frames: float,
	ball_speed_multiplier: float,
	ball_fan_degrees: float,
	grenade_explosion_duration_frames: float,
	flash_limit: int
) -> Dictionary:
	var collision_state: Dictionary = resolve_runtime_collision(
		projectile,
		fps_scale,
		context,
		field_size,
		default_size,
		rotor_base_speed,
		field_width
	)
	if collision_state.is_empty():
		return {}
	var next_projectile: Dictionary = CommandoFirearmValueUtils.get_dict(collision_state.get("projectile", projectile))
	if index >= 0 and index < projectiles.size():
		projectiles[index] = next_projectile
	var reason: String = str(collision_state.get("reason", ""))
	if reason == "":
		return {}
	return detonate_runtime_projectile_at_index(
		projectiles,
		index,
		impact_flashes,
		runtime_owner,
		next_projectile,
		reason,
		context,
		deps,
		weapon_profiles,
		weapon_profile_overrides,
		weapon_hit_feedback,
		hit_feedback_profile_overrides,
		base_weapon_id,
		field_width,
		cooldown_frames,
		ball_speed_multiplier,
		ball_fan_degrees,
		grenade_explosion_duration_frames,
		flash_limit
	)


static func clamp_projectile(projectile: Dictionary, field_size: Vector2, default_size: Vector2) -> Dictionary:
	var next_projectile: Dictionary = projectile.duplicate(true)
	var pos: Vector2 = CommandoFirearmValueUtils.get_vector2(next_projectile.get("pos", Vector2.ZERO), Vector2.ZERO)
	var size: Vector2 = CommandoFirearmValueUtils.get_vector2(next_projectile.get("size", default_size), default_size)
	var half: Vector2 = size * 0.5
	pos.x = clamp(pos.x, half.x, field_size.x - half.x)
	pos.y = clamp(pos.y, half.y, field_size.y - half.y)
	next_projectile["pos"] = pos
	return next_projectile


static func get_homing_velocity(
	pos: Vector2,
	projectile: Dictionary,
	target: Vector2,
	fps_scale: float
) -> Vector2:
	if bool(projectile.get("manual_control", false)):
		return CommandoFirearmValueUtils.get_vector2(projectile.get("velocity", Vector2.ZERO), Vector2.ZERO)
	var speed: float = float(projectile.get("speed", 8.8))
	var desired: Vector2 = target - pos
	if desired.length() <= 0.001:
		return CommandoFirearmValueUtils.get_vector2(projectile.get("velocity", Vector2.UP * speed), Vector2.UP * speed)
	desired = desired.normalized() * speed
	var current: Vector2 = CommandoFirearmValueUtils.get_vector2(projectile.get("velocity", Vector2.UP * speed), Vector2.UP * speed)
	return current.lerp(desired, clamp(0.08 * max(0.0, fps_scale), 0.0, 0.42))


static func _apply_runtime_fire_sheet_state(runtime_owner: Object, options: Dictionary) -> void:
	var fire_sheet_state: Dictionary = CommandoFirearmFireSheetResolver.build_animation_state(
		"suicide_drone",
		float(options.get("fire_sheet_default_frames", 0.0)),
		float(options.get("fire_sheet_long_frames", 0.0)),
		int(options.get("fire_sheet_frame_count", 1))
	)
	if fire_sheet_state.is_empty():
		return
	runtime_owner.set("weapon_fire_sheet_id", str(fire_sheet_state.get("id", "")))
	runtime_owner.set("weapon_fire_sheet_timer_frames", float(fire_sheet_state.get("timer_frames", 0.0)))
	runtime_owner.set("weapon_fire_sheet_max_frames", float(fire_sheet_state.get("max_frames", 0.0)))


static func build_fire_result(
	updated_weapon: Dictionary,
	ammo_current: int,
	ammo_max: int,
	grace_frames: float,
	special_gauge: float
) -> Dictionary:
	return {
		"handled": true,
		"weapon_id": "suicide_drone",
		"fired": true,
		"drone_active": true,
		"ammo_current": int(updated_weapon.get("ammo_current", max(0, ammo_current - 1))),
		"ammo_max": int(updated_weapon.get("ammo_max", ammo_max)),
		"grace_frames": grace_frames,
		"special_gauge": special_gauge,
		"skill_gold_award": 0,
	}


static func build_fire_failed_result(special_gauge: float, reason: String, cooldown_frames: float) -> Dictionary:
	return {
		"handled": true,
		"weapon_id": "suicide_drone",
		"fire_failed": true,
		"failure_reason": reason,
		"cooldown_frames": cooldown_frames,
		"special_gauge": special_gauge,
	}


static func build_active_input_result(projectile: Dictionary, special_gauge: float) -> Dictionary:
	return {
		"handled": true,
		"weapon_id": "suicide_drone",
		"drone_active": true,
		"drone_pos": CommandoFirearmValueUtils.get_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO),
		"drone_velocity": CommandoFirearmValueUtils.get_vector2(projectile.get("velocity", Vector2.ZERO), Vector2.ZERO),
		"grace_frames": float(projectile.get("grace_timer_frames", 0.0)),
		"special_gauge": special_gauge,
	}


static func has_active_projectile(projectiles: Array) -> bool:
	return get_active_projectile_index(projectiles) >= 0


static func get_active_projectile_index(projectiles: Array) -> int:
	for index in range(projectiles.size()):
		var projectile: Dictionary = CommandoFirearmValueUtils.get_dict(projectiles[index])
		if is_projectile(projectile):
			return index
	return -1


static func is_projectile(projectile: Dictionary) -> bool:
	return (
		CommandoFirearmValueUtils.get_projectile_weapon_id(projectile, "") == "suicide_drone"
		and CommandoFirearmValueUtils.get_projectile_kind(projectile) == "drone"
	)


static func build_detonation_result(
	reason: String,
	pos: Vector2,
	hit_boss: bool,
	cooldown_frames: float
) -> Dictionary:
	return {
		"handled": true,
		"weapon_id": "suicide_drone",
		"commando_suicide_drone_detonated": true,
		"commando_suicide_drone_reason": reason,
		"commando_suicide_drone_pos": pos,
		"commando_suicide_drone_hit_boss": hit_boss,
		"commando_suicide_drone_cooldown_frames": cooldown_frames,
	}


static func append_runtime_detonation_flash(
	impact_flashes: Array,
	projectile: Dictionary,
	weapon_profiles: Dictionary,
	weapon_profile_overrides: Dictionary,
	base_weapon_id: String,
	grenade_explosion_duration_frames: float,
	flash_limit: int
) -> void:
	CommandoFirearmImpactFlashResolver.append_flash(
		impact_flashes,
		projectile,
		weapon_profiles,
		weapon_profile_overrides,
		base_weapon_id,
		grenade_explosion_duration_frames,
		flash_limit
	)


static func explosion_hits_runtime_boss(
	projectile: Dictionary,
	context: Dictionary,
	weapon_profiles: Dictionary,
	weapon_profile_overrides: Dictionary,
	field_width: float
) -> bool:
	return CommandoFirearmSuicideDroneGeometry.explosion_hits_boss(
		projectile,
		CommandoFirearmHitGeometry.get_boss_rect(context, field_width),
		CommandoFirearmHitGeometry.get_explosion_radius(
			projectile,
			CommandoFirearmProfileResolver.get_weapon_profile(
				"suicide_drone",
				weapon_profiles,
				weapon_profile_overrides
			)
		)
	)


static func dispatch_miss_detonation_feedback(
	projectile: Dictionary,
	deps: Dictionary,
	weapon_hit_feedback: Dictionary,
	hit_feedback_profile_overrides: Dictionary,
	base_weapon_id: String
) -> void:
	var pos: Vector2 = CommandoFirearmValueUtils.get_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO)
	var velocity: Vector2 = CommandoFirearmValueUtils.get_vector2(projectile.get("velocity", Vector2.ZERO), Vector2.ZERO)
	CommandoFirearmHitFeedbackDispatcher.spawn_shared_impact_particles(
		pos,
		CommandoFirearmValueUtils.get_color(projectile.get("color", Color.WHITE), Color.WHITE),
		velocity,
		1.0,
		deps
	)
	CommandoFirearmHitFeedbackDispatcher.trigger_hit_feedback(
		CommandoFirearmProfileResolver.get_hit_feedback_profile(
			"suicide_drone",
			weapon_hit_feedback,
			hit_feedback_profile_overrides
		),
		deps
	)
	CommandoFirearmHitFeedbackDispatcher.register_ball_hit_pulse(
		pos,
		velocity,
		0.86,
		"suicide_drone",
		deps,
		base_weapon_id
	)
	CommandoFirearmAudioDispatcher.play_impact_audio("suicide_drone", deps)


static func build_runtime_detonation_result(
	reason: String,
	pos: Vector2,
	hit_boss: bool,
	cooldown_frames: float,
	projectile: Dictionary,
	context: Dictionary,
	ball_speed_multiplier: float,
	ball_fan_degrees: float
) -> Dictionary:
	var result: Dictionary = build_detonation_result(reason, pos, hit_boss, cooldown_frames)
	if reason == "ball_hit":
		result.merge(
			CommandoFirearmSuicideDroneBallBoostResolver.build_boost_result(
				projectile,
				context,
				ball_speed_multiplier,
				ball_fan_degrees
			),
			true
		)
	return result


static func detonate_runtime_projectile(
	impact_flashes: Array,
	runtime_owner: Object,
	projectile: Dictionary,
	reason: String,
	context: Dictionary,
	deps: Dictionary,
	weapon_profiles: Dictionary,
	weapon_profile_overrides: Dictionary,
	weapon_hit_feedback: Dictionary,
	hit_feedback_profile_overrides: Dictionary,
	base_weapon_id: String,
	field_width: float,
	cooldown_frames: float,
	ball_speed_multiplier: float,
	ball_fan_degrees: float,
	grenade_explosion_duration_frames: float,
	flash_limit: int
) -> Dictionary:
	append_runtime_detonation_flash(
		impact_flashes,
		projectile,
		weapon_profiles,
		weapon_profile_overrides,
		base_weapon_id,
		grenade_explosion_duration_frames,
		flash_limit
	)
	var pos: Vector2 = CommandoFirearmValueUtils.get_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO)
	var hit_boss: bool = explosion_hits_runtime_boss(
		projectile,
		context,
		weapon_profiles,
		weapon_profile_overrides,
		field_width
	)
	if hit_boss:
		if runtime_owner != null and runtime_owner.has_method("_register_projectile_hit"):
			runtime_owner.call("_register_projectile_hit", projectile, context, deps)
	else:
		if trigger_active_item_fire_zone(projectile, deps, context).is_empty():
			if runtime_owner != null and runtime_owner.has_method("_spawn_lingering_effect"):
				runtime_owner.call("_spawn_lingering_effect", "suicide_drone", projectile, context)
		dispatch_miss_detonation_feedback(
			projectile,
			deps,
			weapon_hit_feedback,
			hit_feedback_profile_overrides,
			base_weapon_id
		)
	CommandoFirearmAudioDispatcher.stop_suicide_drone_audio(deps)
	if runtime_owner != null:
		runtime_owner.set("suicide_drone_cooldown_frames", cooldown_frames)
	return build_runtime_detonation_result(
		reason,
		pos,
		hit_boss,
		cooldown_frames,
		projectile,
		context,
		ball_speed_multiplier,
		ball_fan_degrees
	)


static func detonate_runtime_projectile_at_index(
	projectiles: Array,
	index: int,
	impact_flashes: Array,
	runtime_owner: Object,
	projectile: Dictionary,
	reason: String,
	context: Dictionary,
	deps: Dictionary,
	weapon_profiles: Dictionary,
	weapon_profile_overrides: Dictionary,
	weapon_hit_feedback: Dictionary,
	hit_feedback_profile_overrides: Dictionary,
	base_weapon_id: String,
	field_width: float,
	cooldown_frames: float,
	ball_speed_multiplier: float,
	ball_fan_degrees: float,
	grenade_explosion_duration_frames: float,
	flash_limit: int
) -> Dictionary:
	if index >= 0 and index < projectiles.size():
		projectiles.remove_at(index)
	return detonate_runtime_projectile(
		impact_flashes,
		runtime_owner,
		projectile,
		reason,
		context,
		deps,
		weapon_profiles,
		weapon_profile_overrides,
		weapon_hit_feedback,
		hit_feedback_profile_overrides,
		base_weapon_id,
		field_width,
		cooldown_frames,
		ball_speed_multiplier,
		ball_fan_degrees,
		grenade_explosion_duration_frames,
		flash_limit
	)


static func trigger_active_item_fire_zone(projectile: Dictionary, deps: Dictionary, context: Dictionary = {}) -> Dictionary:
	var registry: Object = deps.get("registry", null)
	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	if active_item_runtime == null:
		active_item_runtime = CommandoFirearmValueUtils.get_instance(registry, "active_item_runtime")
	if active_item_runtime == null or not active_item_runtime.has_method("trigger_molotov_fire_zone"):
		return {}
	# 화염지대는 전장 폭 안으로 x 를 가둔다. owner 없이 부르면 폭이 760 으로 읽혀 넓은 전장(1334)의 오른쪽
	# 폭발이 x=685(가운데)로 끌려왔다(사용자 2026-09-25). 수동 기폭은 deps, 충돌·보스 명중 기폭은 context 가 owner 를 싣는다.
	var battle_owner: Object = deps.get("owner", null)
	if battle_owner == null:
		battle_owner = context.get("owner", null)
	active_item_runtime.trigger_molotov_fire_zone(
		CommandoFirearmValueUtils.get_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO),
		battle_owner,
		registry,
		false,
		{"duration_scale": FIRE_ZONE_DURATION_SCALE}
	)
	return build_active_item_fire_zone_result()


static func build_active_item_fire_zone_result() -> Dictionary:
	return {
		"kind": "fire_zone",
		"duration_frames": ActiveItemThrowController.MOLOTOV_FIRE_DURATION_FRAMES * FIRE_ZONE_DURATION_SCALE,
		"source": "active_item_molotov_fire_zone",
	}

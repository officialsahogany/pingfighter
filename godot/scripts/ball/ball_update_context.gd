extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const HudObstacleLayout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const HudObstacleContext := preload("res://scripts/hud/battle_hud_obstacle_context.gd")
const HudObstacleFrameCache := preload("res://scripts/hud/hud_obstacle_frame_cache.gd")

const BallDependencyContext := preload("res://scripts/ball/ball_dependency_context.gd")
const BallUpdateOwnerSnapshot := preload("res://scripts/ball/ball_update_owner_snapshot.gd")
const BallUpdateStaticConfig := preload("res://scripts/ball/ball_update_static_config.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")

const LIMIT_BOSS_PADDLE_SCALE := 1.07
const MYTHIC_BOSS_PADDLE_SCALE := 1.15

# 레지스트리에 프레임 캐시(hud_obstacle_frame_cache)가 있으면 첫 빌드에서 그 공유 빌더로 다시 묶인다
# (PW-11-b). HUD 피드백 드로어는 hud_obstacle_layout.get_cached_obstacles() 로 물리와 같은 목록을 읽는다.
var hud_obstacle_layout := HudObstacleLayout.new()
var hud_obstacle_context := HudObstacleContext.new()
var dependency_context: Object = BallDependencyContext.new()
var owner_snapshot: Object = BallUpdateOwnerSnapshot.new()
var static_config: Object = BallUpdateStaticConfig.new()


func build_update_context(owner: Object) -> Dictionary:
	var update_context: Dictionary = owner_snapshot.build(owner)
	var static_update_context: Dictionary = static_config.build_update_config(PlayfieldWidthPolicy.get_width(owner))
	_apply_player_paddle_owner_state(static_update_context, owner)
	_apply_boss_paddle_owner_state(static_update_context, owner)
	_apply_ball_owner_state(static_update_context, owner)
	_apply_playfield_width_owner_state(static_update_context, owner)
	for key in static_update_context:
		update_context[key] = static_update_context[key]
	_apply_hud_obstacle_owner_state(update_context, owner)
	_apply_league_speed_policy(update_context)
	_apply_weather_speed_policy(update_context)
	_apply_rally_speed_cap_bonus(update_context)
	_apply_commando_suicide_drone_speed_policy(update_context)
	_apply_lingpet_wild_roar_speed_policy(update_context)
	return update_context


func _apply_hud_obstacle_owner_state(context: Dictionary, owner: Object) -> void:
	var width := float(context.get("width", 760.0))
	var enabled := PlayfieldWidthPolicy.is_full_bleed(width)
	var registry: Object = owner_snapshot.get_owner_value(owner, "gameplay_modules", null)
	if (not enabled or not bool(context.get("ball_active", false))) and registry != null and registry.has_method("get_cached_instance"):
		var hits: Object = registry.get_cached_instance("hud_obstacle_hit_state")
		if hits != null:
			hits.reset()
		var dwell: Object = registry.get_cached_instance("hud_bumper_dwell_state")
		if dwell != null:
			dwell.reset()
	if not enabled:
		return
	context["combat_phase_active"] = is_combat_phase_active(registry)
	var shared: Object = HudObstacleFrameCache.resolve_shared(registry)
	var hud_context: Dictionary
	if shared != null:
		if not is_same(hud_obstacle_layout, shared.layout):
			hud_obstacle_layout = shared.layout
			hud_obstacle_context = shared.context_builder
		hud_context = shared.get_context(owner, width, 750.0)
		context["hud_obstacles"] = shared.get_obstacles(owner, width, 750.0)
	else:
		hud_context = hud_obstacle_context.build(owner, width, 750.0)
		context["hud_obstacles"] = hud_obstacle_layout.build_obstacles(width, 750.0, hud_context)
	context["hud_skill_form"] = str(hud_context.get("skill_form", ""))
	context["special_gauge_max"] = float(owner_snapshot.get_owner_value(owner, "special_gauge_max", 500.0))


static func is_combat_phase_active(registry: Object) -> bool:
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner") if registry != null and registry.has_method("get_cached_instance") else null
	# Ordinary non-Tower battles are COMBAT too.
	return flow == null or not flow.is_active() or str(flow.get_phase_name()) == "COMBAT"


func build_update_deps(registry, runtime_context: Dictionary = {}) -> Dictionary:
	var deps: Dictionary = dependency_context.build_update_deps(registry, runtime_context)
	if runtime_context.has("hud_obstacles") and registry != null and registry.has_method("get_cached_instance"):
		deps["hud_obstacle_hit_state"] = registry.get_cached_instance("hud_obstacle_hit_state")
		deps["hud_bumper_dwell_state"] = registry.get_cached_instance("hud_bumper_dwell_state")
	return deps


func build_round_deps(registry, runtime_context: Dictionary = {}) -> Dictionary:
	return dependency_context.build_round_deps(registry, runtime_context)


func build_reset_config(owner: Object) -> Dictionary:
	var player_pos: Vector2 = owner_snapshot.get_owner_vector2(owner, "player_pos", Vector2.ZERO)
	var config: Dictionary = static_config.build_reset_config(
		player_pos,
		owner_snapshot.get_owner_vector2(owner, "boss_pos", Vector2.ZERO)
	)
	config["player_paddle_width"] = max(1.0, float(owner_snapshot.get_owner_value(
		owner,
		"player_paddle_width",
		config.get("player_paddle_width", 155.0)
	)))
	config["player_paddle_height"] = max(1.0, float(owner_snapshot.get_owner_value(
		owner,
		"player_paddle_height",
		config.get("player_paddle_height", 50.0)
	)))
	config["player_y"] = PlayfieldWidthPolicy.get_player_lane_y(PlayfieldWidthPolicy.get_width(owner), float(config["player_paddle_height"]))
	config["boss_paddle_width"] = _get_boss_paddle_width(owner, float(config.get("boss_paddle_width", 100.0)))
	_apply_playfield_width_owner_state(config, owner)
	# Round reset follows the new stage width even if boss_pos still belongs to the previous stage.
	config["boss_y"] = PlayfieldWidthPolicy.get_boss_lane_y(PlayfieldWidthPolicy.get_width(owner))
	return config


func build_serve_config(owner: Object) -> Dictionary:
	var config: Dictionary = static_config.build_serve_config(
		owner_snapshot.get_owner_vector2(owner, "player_pos", Vector2.ZERO),
		owner_snapshot.get_owner_vector2(owner, "boss_pos", Vector2.ZERO)
	)
	config["player_paddle_width"] = max(1.0, float(owner_snapshot.get_owner_value(
		owner,
		"player_paddle_width",
		config.get("player_paddle_width", 155.0)
	)))
	config["boss_paddle_width"] = _get_boss_paddle_width(owner, float(config.get("boss_paddle_width", 100.0)))
	config["boss_hitbox_height"] = max(1.0, float(owner_snapshot.get_owner_value(
		owner,
		"boss_hitbox_height",
		config.get("boss_hitbox_height", 40.0)
	)))
	_apply_ball_owner_state(config, owner)
	config["ball_visual_type"] = str(owner_snapshot.get_owner_value(owner, "ball_visual_type", "energy"))
	_apply_playfield_width_owner_state(config, owner)
	return config


func _apply_playfield_width_owner_state(context: Dictionary, owner: Object) -> void:
	context["width"] = PlayfieldWidthPolicy.get_width(owner)
	context["play_right"] = PlayfieldWidthPolicy.get_width(owner)


func _apply_ball_owner_state(context: Dictionary, owner: Object) -> void:
	var default_size: float = maxf(4.0, float(context.get("ball_size", 28.6)))
	var ball_size: float = maxf(4.0, float(owner_snapshot.get_owner_value(owner, "ball_size", default_size)))
	var default_render_radius: float = maxf(2.0, float(context.get("ball_render_radius", default_size * 0.5)))
	context["ball_size"] = ball_size
	context["ball_render_radius"] = default_render_radius * ball_size / default_size


func _apply_player_paddle_owner_state(context: Dictionary, owner: Object) -> void:
	var default_size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
	var paddle_width: float = max(1.0, float(owner_snapshot.get_owner_value(owner, "player_paddle_width", default_size.x)))
	var paddle_height: float = max(1.0, float(owner_snapshot.get_owner_value(owner, "player_paddle_height", default_size.y)))
	context["player_paddle_size"] = Vector2(paddle_width, paddle_height)
	context["paddle_width"] = paddle_width
	context["gauge_max"] = max(1.0, float(owner_snapshot.get_owner_value(owner, "special_gauge_max", context.get("gauge_max", 500.0))))
	var player_pos: Vector2 = owner_snapshot.get_owner_vector2(
		owner,
		"player_pos",
		Vector2(0.0, float(context.get("player_y", 700.0)))
	)
	context["player_y"] = player_pos.y


func _apply_boss_paddle_owner_state(context: Dictionary, owner: Object) -> void:
	context["boss_y"] = PlayfieldWidthPolicy.get_boss_y(owner)
	var default_size: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var boss_width: float = _get_boss_paddle_width(owner, default_size.x)
	var boss_height: float = max(1.0, float(owner_snapshot.get_owner_value(owner, "boss_hitbox_height", default_size.y)))
	context["boss_paddle_size"] = Vector2(boss_width, boss_height)
	context["boss_paddle_width"] = boss_width
	context["boss_hitbox_height"] = boss_height
	# Lingpet 난쟁이마술: a CENTERED collision shrink. boss_paddle_size stays full
	# (so the boss render center, which reads boss_paddle_width, never drifts); the
	# collision detector re-centers the shrunk hit rect on the unchanged center.
	context["boss_collision_shrink_scale"] = _get_dwarf_magic_shrink_scale(owner)
	# Molewang tunnel return: the effects path publishes the block through the
	# owner (GRT-018), the ball path reads it here for the collision detector.
	context["boss_collision_blocked"] = bool(owner_snapshot.get_owner_value(
		owner,
		"stage2_molewang_tunnel_boss_collision_blocked",
		false
	))


func _get_dwarf_magic_shrink_scale(owner: Object) -> float:
	if not bool(owner_snapshot.get_owner_value(owner, "lingpet_dwarf_magic_shrink_active", false)):
		return 1.0
	return clamp(float(owner_snapshot.get_owner_value(owner, "lingpet_dwarf_magic_shrink_scale", 1.0)), 0.2, 1.0)


func _get_boss_paddle_width(owner: Object, fallback_width: float) -> float:
	var ai_mode: String = _normalize_league_mode(str(owner_snapshot.get_owner_value(owner, "ai_mode", "champion")))
	var league_scale: float = _get_league_boss_paddle_scale(ai_mode)
	var league_width: float = max(1.0, fallback_width) * league_scale
	var owner_width: float = max(1.0, float(owner_snapshot.get_owner_value(owner, "boss_paddle_width", league_width)))
	if league_scale > 1.0:
		return max(owner_width, league_width)
	return owner_width


func _get_league_boss_paddle_scale(ai_mode: String) -> float:
	match ai_mode:
		"mythic":
			return MYTHIC_BOSS_PADDLE_SCALE
		"limit":
			return LIMIT_BOSS_PADDLE_SCALE
		_:
			return 1.0


func _apply_league_speed_policy(context: Dictionary) -> void:
	var ai_mode: String = _normalize_league_mode(str(context.get("ai_mode", "champion")))
	if ai_mode == "limit":
		var limit_speed_cap: float = float(context.get("limit_max_ball_speed", 29.0))
		context["max_ball_speed"] = limit_speed_cap
		context["impact_boost_max_ball_speed"] = limit_speed_cap
		context["speed_limit_disabled"] = false
		return
	if ai_mode != "mythic":
		return
	var mythic_speed_limit: float = float(context.get("mythic_max_ball_speed", 32.0))
	context["max_ball_speed"] = mythic_speed_limit
	context["impact_boost_max_ball_speed"] = mythic_speed_limit
	context["speed_limit_disabled"] = false


func _apply_weather_speed_policy(context: Dictionary) -> void:
	if _is_fire_weather_active(context):
		var fire_speed_limit: float = float(context.get("fire_weather_max_ball_speed", 35.0))
		context["max_ball_speed"] = fire_speed_limit
		context["impact_boost_max_ball_speed"] = fire_speed_limit
		context["fire_weather_speed_cap_active"] = true
		context["speed_limit_disabled"] = false


func _apply_rally_speed_cap_bonus(context: Dictionary) -> void:
	var bonus_max: float = max(0.0, float(context.get("rally_speed_cap_bonus_max", 10.0)))
	var bonus: float = clamp(float(context.get("rally_speed_cap_bonus", 0.0)), 0.0, bonus_max)
	if bonus <= 0.0:
		return
	context["max_ball_speed"] = float(context.get("max_ball_speed", 26.0)) + bonus
	context["impact_boost_max_ball_speed"] = float(context.get("impact_boost_max_ball_speed", 26.0)) + bonus
	if bool(context.get("fire_weather_speed_cap_active", false)):
		context["fire_weather_max_ball_speed"] = float(context.get("fire_weather_max_ball_speed", 35.0)) + bonus


func _apply_commando_suicide_drone_speed_policy(context: Dictionary) -> void:
	var active: bool = bool(context.get("commando_suicide_drone_ball_boost_active", false))
	context["commando_suicide_drone_speed_limit_disabled"] = active
	if active:
		context["speed_limit_disabled"] = true


func _apply_lingpet_wild_roar_speed_policy(context: Dictionary) -> void:
	var active: bool = bool(context.get("lingpet_wild_roar_ball_boost_active", false))
	context["lingpet_wild_roar_speed_limit_disabled"] = active
	if active:
		context["speed_limit_disabled"] = true


func _is_fire_weather_active(context: Dictionary) -> bool:
	return bool(context.get("weather_active", false)) and str(context.get("weather_type", "")) == "fire"


func _normalize_league_mode(mode: String) -> String:
	return BattleSceneConfig.normalize_league_mode(mode)

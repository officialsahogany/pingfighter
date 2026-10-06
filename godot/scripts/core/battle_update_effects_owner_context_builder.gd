extends RefCounted

const HudObstacleFrameCache := preload("res://scripts/hud/hud_obstacle_frame_cache.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BossEnragedPolicy := preload("res://scripts/stages/common/boss_enraged_policy.gd")

const BALL_SIZE: float = 28.6
const WIDTH: float = 760.0
const HEIGHT: float = 750.0
const PLAY_LEFT: float = 0.0
const PLAY_RIGHT: float = WIDTH
const BOSS_PADDLE_WIDTH: float = 100.0
const BOSS_HITBOX_HEIGHT: float = 40.0
const BOSS_Y: float = PlayfieldWidthPolicy.DEFAULT_BOSS_LANE_Y
const GAUGE_MAX: float = 500.0


func build_context(owner: Object, registry: Object, character_type: String, dash_snapshot: Dictionary) -> Dictionary:
	var round_state: Object = _get_instance(registry, "round_flow_state")
	var paddle_width: float = maxf(1.0, float(_get_owner_value(owner, "player_paddle_width", 155.0)))
	var rope_bounds := _player_rope_bounds(registry, paddle_width)
	return {
		"owner": owner,
		"registry": registry,
		"current_msec": Time.get_ticks_msec(),
		"current_stage": int(_get_owner_value(owner, "current_stage", 1)),
		"stage1_boss_variant": str(_get_owner_value(owner, "stage1_boss_variant", "dalji")),
		"stage_boss_variant": str(_get_owner_value(owner, "stage_boss_variant", "")),
		"ai_mode": str(_get_owner_value(owner, "ai_mode", "champion")),
		"enraged_boss_active": bool(_get_owner_value(owner, "enraged_boss_active", false)),
		# 탑 분노 전투 시작 변신 진행도(round_flow_state, 아니면 -1): 효과 경로가 떨림·폭발 소리와 화면 흔들림을 낸다.
		"boss_enraged_transformation_progress": _get_enraged_transformation_progress(round_state),
		"boss_skill_cooldown_tick_scale": _get_boss_skill_cooldown_tick_scale(owner),
		"selected_character_type": character_type,
		"width": PlayfieldWidthPolicy.get_width(owner),
		"height": HEIGHT,
		"play_left": PLAY_LEFT,
		"play_right": PlayfieldWidthPolicy.get_width(owner),
		"dash_snapshot": dash_snapshot,
		"drive_text_timer_frames": float(_get_owner_value(owner, "drive_text_timer_frames", 0.0)),
		"ball_pos": _get_owner_vector2(owner, "ball_pos", Vector2.ZERO),
		"ball_vel": _get_owner_vector2(owner, "ball_vel", Vector2.ZERO),
		"ball_active": bool(_get_owner_value(owner, "ball_active", false)),
		"stage3_kuromi_ball_hidden": bool(_get_owner_value(owner, "stage3_kuromi_ball_hidden", false)),
		"waiting_for_serve": _is_waiting_for_serve(round_state),
		"ball_impact_boost": float(_get_owner_value(owner, "ball_impact_boost", 1.0)),
		"ball_size": maxf(4.0, float(_get_owner_value(owner, "ball_size", BALL_SIZE))),
		"special_gauge": float(_get_owner_value(owner, "special_gauge", 0.0)),
		"gauge_max": max(1.0, float(_get_owner_value(owner, "special_gauge_max", GAUGE_MAX))),
		"player_speed": float(_get_owner_value(owner, "player_speed", 0.0)),
		"player_collision_cooldown": float(_get_owner_value(owner, "player_collision_cooldown", 0.0)),
		"player_pos": _get_owner_vector2(owner, "player_pos", Vector2.ZERO),
		# 풀블리드 HUD 구슬 로프 경계(패들 왼쪽 가장자리 최소 / 오른쪽 가장자리 최대). 효과 경로의 강제 이동
		# (바나나 미끄럼 등)도 구슬 뒤로 넘어가지 못하게(피드백26-6, 2026-09-16). 760 은 ±INF.
		"player_rope_left": rope_bounds.x,
		"player_rope_right": rope_bounds.y,
		# 피드백28 B2: 무혼 드랍 등 효과 경로의 낙하물이 HUD 장애물을 벽으로 보도록 프레임 공유 목록(복사 없음)을 싣는다.
		"hud_obstacles": _hud_obstacles(owner, registry),
		"player_paddle_size": Vector2(
			paddle_width,
			max(1.0, float(_get_owner_value(owner, "player_paddle_height", 50.0)))
		),
		"boss_pos": _get_owner_vector2(owner, "boss_pos", Vector2.ZERO),
		"boss_vel": float(_get_owner_value(owner, "boss_vel", 0.0)),
		"boss_y": PlayfieldWidthPolicy.get_boss_y(owner),
		"boss_collision_cooldown": float(_get_owner_value(owner, "boss_collision_cooldown", 0.0)),
		"boss_paddle_width": max(1.0, float(_get_owner_value(owner, "boss_paddle_width", BOSS_PADDLE_WIDTH))),
		"boss_hitbox_height": max(1.0, float(_get_owner_value(owner, "boss_hitbox_height", BOSS_HITBOX_HEIGHT))),
		"lingpet_puppet_grab_active": bool(_get_owner_value(owner, "lingpet_puppet_grab_active", false)),
		"stage2_molewang_tunnel_scripted_active": bool(_get_owner_value(owner, "stage2_molewang_tunnel_scripted_active", false)),
		"lingpet_star_coil_freeze_boss_skill_cd": bool(_get_owner_value(owner, "lingpet_star_coil_freeze_boss_skill_cd", false)),
		"commando_suicide_drone_ball_boost_active": bool(_get_owner_value(owner, "commando_suicide_drone_ball_boost_active", false)),
		"commando_suicide_drone_ball_restore_speed": float(_get_owner_value(owner, "commando_suicide_drone_ball_restore_speed", 0.0)),
		"commando_suicide_drone_ball_boosted_speed": float(_get_owner_value(owner, "commando_suicide_drone_ball_boosted_speed", 0.0)),
		"lingpet_wild_roar_ball_boost_active": bool(_get_owner_value(owner, "lingpet_wild_roar_ball_boost_active", false)),
		"lingpet_wild_roar_ball_restore_speed": float(_get_owner_value(owner, "lingpet_wild_roar_ball_restore_speed", 0.0)),
		"blacksmith_umbrella_open": bool(_get_owner_value(owner, "blacksmith_umbrella_open", false)),
		"blacksmith_umbrella_anim_timer": float(_get_owner_value(owner, "blacksmith_umbrella_anim_timer", 0.0)),
		"blacksmith_umbrella_retracting": bool(_get_owner_value(owner, "blacksmith_umbrella_retracting", false)),
		"blacksmith_umbrella_anim_direction": int(_get_owner_value(owner, "blacksmith_umbrella_anim_direction", 1)),
		"blacksmith_umbrella_open_ratio": clamp(float(_get_owner_value(owner, "blacksmith_umbrella_open_ratio", 0.0)), 0.0, 1.0),
		"blacksmith_thor_shield_open_ratio": clamp(float(_get_owner_value(owner, "blacksmith_thor_shield_open_ratio", 0.0)), 0.0, 1.0),
		"blacksmith_umbrella_raise_amount": clamp(float(_get_owner_value(owner, "blacksmith_umbrella_raise_amount", 0.0)), 0.0, 1.0),
		"blacksmith_umbrella_shield_open_amount": clamp(float(_get_owner_value(owner, "blacksmith_umbrella_shield_open_amount", 0.0)), 0.0, 1.0),
		"blacksmith_umbrella_visual_state": str(_get_owner_value(owner, "blacksmith_umbrella_visual_state", "closed")),
		"blacksmith_umbrella_folded": bool(_get_owner_value(owner, "blacksmith_umbrella_folded", true)),
		"blacksmith_umbrella_deployed": bool(_get_owner_value(owner, "blacksmith_umbrella_deployed", false)),
		"blacksmith_umbrella_swing_active": bool(_get_owner_value(owner, "blacksmith_umbrella_swing_active", false)),
		"blacksmith_umbrella_gauge": int(_get_owner_value(owner, "blacksmith_umbrella_gauge", 5)),
		"blacksmith_umbrella_gauge_max": int(_get_owner_value(owner, "blacksmith_umbrella_gauge_max", 5)),
		"blacksmith_umbrella_gauge_gain": float(_get_owner_value(owner, "blacksmith_umbrella_gauge_gain", 60.0)),
	}


func _get_enraged_transformation_progress(round_state: Object) -> float:
	if round_state == null or not round_state.has_method("get_enraged_transformation_progress"):
		return -1.0
	return float(round_state.get_enraged_transformation_progress())


func _is_waiting_for_serve(round_state: Object) -> bool:
	if round_state == null or not round_state.has_method("is_waiting_for_serve"):
		return true
	return bool(round_state.is_waiting_for_serve())


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


# PW-11-b 프레임 공유 HUD 장애물(hud_obstacle_frame_cache). 캐시가 없거나 760/비풀블리드면 빈 배열.
func _hud_obstacles(owner: Object, registry: Object) -> Array:
	var shared: Object = HudObstacleFrameCache.resolve_shared(registry)
	if shared == null or owner == null:
		return []
	return shared.get_obstacles(owner, PlayfieldWidthPolicy.get_width(owner), HEIGHT)


# 플레이어 조작 config 빌더가 마지막으로 계산한 로프 경계를 그대로 읽는다(장애물 재빌드 없음).
func _player_rope_bounds(registry: Object, paddle_width: float) -> Vector2:
	var builder: Object = null
	if registry != null and registry.has_method("get_cached_instance"):
		builder = registry.get_cached_instance("battle_scene_player_control_config_builder")
	var rope_context: Object = builder.get("rope_context") if builder != null else null
	if rope_context == null or not rope_context.has_method("get_player_edge_bounds"):
		return Vector2(-INF, INF)
	return rope_context.get_player_edge_bounds(paddle_width)


# 기획서 결정 1(분노 공통 강화): 원본 분노 변형이 없는 보스는 스킬 쿨타임 0.8배.
# 보스 스킬 소유자들은 이 배율을 쿨타임 감소 자리에서만 곱한다.
func _get_boss_skill_cooldown_tick_scale(owner: Object) -> float:
	return BossEnragedPolicy.get_skill_cooldown_tick_scale(BossEnragedPolicy.is_generic_boost_active_for_variants(
		bool(_get_owner_value(owner, "enraged_boss_active", false)),
		int(_get_owner_value(owner, "current_stage", 1)),
		_get_owner_value(owner, "stage1_boss_variant", "dalji"),
		_get_owner_value(owner, "stage_boss_variant", "")
	))


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	return BattleSceneOwnerReader.get_value(owner, key, fallback)


func _get_owner_vector2(owner: Object, key: String, fallback: Vector2) -> Vector2:
	return BattleSceneOwnerReader.get_vector2(owner, key, fallback)

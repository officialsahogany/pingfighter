extends RefCounted

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const SmasherVoidPhantomState := preload("res://scripts/characters/smasher_void_phantom_state.gd")
const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")

const WIDTH: float = 760.0
const PLAY_LEFT: float = 0.0
const PLAY_RIGHT: float = WIDTH
const PADDLE_WIDTH: float = 155.0
const BOSS_PADDLE_WIDTH: float = 100.0
const MYTHIC_BOSS_PADDLE_SCALE: float = 1.15
const BALL_SIZE: float = 28.6
const BOSS_Y: float = 25.0
const BOSS_HITBOX_HEIGHT: float = 40.0
const LIMIT_BOSS_PADDLE_SCALE: float = 1.07
const HITBOX_PADDING: float = 5.0
const DEFAULT_BOSS_MISTAKE_CHANCE: float = 0.10
const STAGE2_BOSS_MISTAKE_CHANCE: float = 0.09
const STAGE3_MENHERA_MISTAKE_CHANCE: float = 0.08
const STAGE4_PONK_MISTAKE_CHANCE: float = 0.07
const JUNIOR_DEFAULT_BOSS_MISTAKE_CHANCE: float = 0.15
const JUNIOR_STAGE1_DALJI_BOSS_MISTAKE_CHANCE: float = 0.20
const JUNIOR_BOSS_MISTAKE_STAGE_RATE: float = 0.01
const DEFAULT_BOSS_MISTAKE_ERROR_MIN: float = 78.0
const DEFAULT_BOSS_MISTAKE_ERROR_MAX: float = 140.0
const DEFAULT_BOSS_MISTAKE_SPEED_SCALE: float = 4.5
const MYTHIC_BOSS_MISTAKE_BASE_CHANCE: float = 0.05
const MYTHIC_BOSS_MISTAKE_STAGE_RATE: float = 0.005
const MYTHIC_BOSS_MISTAKE_MIN_CHANCE: float = 0.005
const MYTHIC_BOSS_MISTAKE_ERROR_MIN: float = 0.0
const MYTHIC_BOSS_MISTAKE_ERROR_MAX: float = 20.0
const MYTHIC_BOSS_MISTAKE_SPEED_SCALE: float = 4.5
const LIMIT_BOSS_MISTAKE_CHANCE: float = 0.07
const LIMIT_BOSS_MISTAKE_ERROR_MIN: float = 40.0
const LIMIT_BOSS_MISTAKE_ERROR_MAX: float = 80.0
const LIMIT_BOSS_MISTAKE_SPEED_SCALE: float = 4.5
# 킥 읽기 실패: 잔영회신보 / 등벽비룡각이 공을 맞힌 1회에 대해서만 굴리는 별도
# 판정이다. 극한(limit) 40~80px / 초월(mythic) 0~20px 오차는 보스 패들 반폭 +
# 여유(72.8 / 76.8px)를 못 넘어 사실상 전부 막히므로, 두 무공만 '완전히 비켜나는'
# 실수를 따로 준다. 일반 실수율(BOSS_MISTAKE_CHANCE 계열)은 건드리지 않는다 —
# 그쪽을 올리면 다른 캐릭터의 평범한 공까지 같이 쉬워진다.
# 스테이지가 올라가도 감소시키지 않는다(초월 일반 실수율과 다른 점).
const LIMIT_BOSS_KICK_READ_FAILURE_CHANCE: float = 0.12
const MYTHIC_BOSS_KICK_READ_FAILURE_CHANCE: float = 0.08
# 잔영회신보에서 곧바로 이어진 등벽비룡각은 보스가 한 번 더 읽어야 해서 가산.
const BOSS_KICK_READ_FAILURE_CHAIN_BONUS: float = 0.04
# Ghost shot has an independent tuning handle even though it reuses the kick
# read-failure geometry and lifecycle rail. Junior's ordinary miss envelope is
# already wide enough, so its special chance remains a strict zero.
const JUNIOR_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE: float = 0.0
const CHAMPION_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE: float = 0.65
const LIMIT_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE: float = 0.90
const MYTHIC_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE: float = 1.00
const BASE_BOSS_ACCEL: float = 0.798
const BASE_BOSS_DECEL: float = 0.798
const BASE_BOSS_MAX_SPEED: float = 6.3175
const BASE_BOSS_DASH_MAX_DISTANCE: float = 316.8
const BASE_BOSS_DASH_COOLDOWN_MIN_SECONDS: float = 40.0
const BASE_BOSS_DASH_COOLDOWN_MAX_SECONDS: float = 55.0
const CHAMPION_BOSS_SPEED_MULTIPLIER: float = 1.5
const JUNIOR_BOSS_MOVEMENT_MULTIPLIER: float = 0.90
const LIMIT_BOSS_MOVEMENT_MULTIPLIER: float = 1.11
const MYTHIC_BOSS_MOVEMENT_MULTIPLIER: float = 1.2307692308
const DEFAULT_BOSS_DASH_TRIGGER_CHANCE: float = 0.30
const LIMIT_BOSS_DASH_TRIGGER_CHANCE: float = 0.60
const MYTHIC_BOSS_DASH_TRIGGER_CHANCE: float = 1.0
const DEFAULT_BOSS_DASH_MAX_TOKENS: int = 1
const MYTHIC_BOSS_DASH_MAX_TOKENS: int = 2
const MYTHIC_STAGE5_BOSS_DASH_MAX_TOKENS: int = 3
const BOSS_STAGE_SPEED_RATE: float = 0.03
const BOSS_STAGE_SPEED_CAP: float = 0.50
const BOSS_DASH_DISTANCE_STAGE_RATE: float = 0.05
const BOSS_DASH_COOLDOWN_STAGE_RATE: float = 0.05
const BOSS_DASH_COOLDOWN_MIN_MULTIPLIER: float = 0.20

var character_runtime: Object = PlayerCharacterRuntime.new()


func build_context(owner: Object, registry: Object) -> Dictionary:
	var current_stage: int = int(_get_owner_value(owner, "current_stage", 1))
	var character_type: String = character_runtime.normalize(_get_owner_value(owner, "selected_character_type", PlayerCharacterRuntime.SMASHER))
	var context: Dictionary = _build_base_context(owner, registry, current_stage, character_type)
	_merge_shared_context(context, registry, character_type)
	_merge_stage_context(context, registry, current_stage)
	_merge_character_context(context, registry, character_type)
	var prediction_motion_multiplier := float(context.get("ball_motion_step_multiplier", 1.0))
	if not is_equal_approx(prediction_motion_multiplier, 1.0):
		var prediction_velocity: Variant = context.get("ball_vel", Vector2.ZERO)
		context["ball_vel"] = (prediction_velocity as Vector2) * prediction_motion_multiplier if prediction_velocity is Vector2 else Vector2.ZERO
		context["wall_leap_prediction_motion_multiplier"] = prediction_motion_multiplier
	return context


func _build_base_context(owner: Object, registry: Object, current_stage: int, character_type: String) -> Dictionary:
	var round_state: Object = _get_instance(registry, "round_flow_state")
	var power_state: Object = _get_instance(registry, "smasher_power_smash_state") if _is_smasher(character_type) else null
	var ai_mode: String = str(_get_owner_value(owner, "ai_mode", "champion"))
	var boss_movement_profile: Dictionary = _build_boss_movement_profile(owner, current_stage, ai_mode)
	var boss_dash_profile: Dictionary = _build_boss_dash_profile(current_stage)
	var boss_mistake_profile: Dictionary = _build_boss_mistake_profile(current_stage, ai_mode)
	var real_ball_pos: Vector2 = _get_owner_vector2(owner, "ball_pos", Vector2.ZERO)
	var real_ball_vel: Vector2 = _get_owner_vector2(owner, "ball_vel", Vector2.ZERO)
	var phantom_ball_context: Dictionary = _get_void_phantom_deception_context(registry, real_ball_pos, real_ball_vel)
	return {
		"width": WIDTH,
		"play_left": PLAY_LEFT,
		"play_right": PLAY_RIGHT,
		"current_stage": current_stage,
		"stage1_boss_variant": str(_get_owner_value(owner, "stage1_boss_variant", "dalji")),
		"ai_mode": ai_mode,
		"boss_paddle_width": _get_boss_paddle_width(owner, ai_mode),
		# 예측이 '보스가 지금 어디 있는가'를 알아야 하는 판정(킥 읽기 실패의 회피
		# 방향 / 도달 가능성)에 쓴다. boss_pos는 패들 좌상단이라 중심으로 환산.
		"boss_center_x": _get_owner_vector2(owner, "boss_pos", Vector2.ZERO).x + _get_boss_paddle_width(owner, ai_mode) * 0.5,
		# ⚠️속도까지 있어야 도달 판정이 성립한다. 회피 방향과 반대로 달리는 중이면
		# 보스는 먼저 감속·역전해야 하고, 정지 가정은 그 비용을 통째로 빼먹는다.
		"boss_vel_x": float(_get_owner_value(owner, "boss_vel", 0.0)),
		"boss_stage_speed_multiplier": boss_movement_profile["boss_stage_speed_multiplier"],
		"boss_league_movement_multiplier": boss_movement_profile["boss_league_movement_multiplier"],
		"boss_max_speed": boss_movement_profile["boss_max_speed"],
		"boss_movement_accel": boss_movement_profile["boss_movement_accel"],
		"boss_movement_decel": boss_movement_profile["boss_movement_decel"],
		"boss_movement_max_speed": boss_movement_profile["boss_movement_max_speed"],
		"boss_dash_enabled": _is_boss_dash_enabled(current_stage),
		"boss_dash_max_tokens": _get_boss_dash_max_tokens(ai_mode, current_stage),
		"boss_dash_stage_distance_multiplier": boss_dash_profile["boss_dash_stage_distance_multiplier"],
		"boss_dash_stage_cooldown_multiplier": boss_dash_profile["boss_dash_stage_cooldown_multiplier"],
		"boss_dash_max_distance": boss_dash_profile["boss_dash_max_distance"],
		"boss_dash_trigger_chance": _get_boss_dash_trigger_chance(ai_mode),
		"boss_dash_chain_enabled": _is_boss_dash_chain_enabled(ai_mode, current_stage),
		"boss_dash_chain_trigger_chance": _get_boss_dash_chain_trigger_chance(ai_mode),
		"boss_dash_cooldown_min_seconds": boss_dash_profile["boss_dash_cooldown_min_seconds"],
		"boss_dash_cooldown_max_seconds": boss_dash_profile["boss_dash_cooldown_max_seconds"],
		"boss_dash_stun_seconds": 0.60,
		"boss_mistake_chance": boss_mistake_profile["boss_mistake_chance"],
		"boss_mistake_error_min": boss_mistake_profile["boss_mistake_error_min"],
		"boss_mistake_error_max": boss_mistake_profile["boss_mistake_error_max"],
		"boss_mistake_speed_scale": boss_mistake_profile["boss_mistake_speed_scale"],
		"boss_kick_read_failure_chance": boss_mistake_profile["boss_kick_read_failure_chance"],
		"boss_kick_read_failure_chain_bonus": boss_mistake_profile["boss_kick_read_failure_chain_bonus"],
		"boss_ghost_shot_read_failure_chance": _get_ghost_shot_read_failure_chance(ai_mode),
		"ghost_shot_read_event_id": (
			int(power_state.get_ghost_shot_read_event_id())
			if power_state != null and power_state.has_method("get_ghost_shot_read_event_id")
			else 0
		),
		"ball_active": bool(_get_owner_value(owner, "ball_active", false)),
		"lingpet_puppet_grab_active": bool(_get_owner_value(owner, "lingpet_puppet_grab_active", false)),
		"lingpet_sand_prison_clamp_active": bool(_get_owner_value(owner, "lingpet_sand_prison_clamp_active", false)),
		"lingpet_sand_prison_cage_left": float(_get_owner_value(owner, "lingpet_sand_prison_cage_left", 0.0)),
		"lingpet_sand_prison_cage_right": float(_get_owner_value(owner, "lingpet_sand_prison_cage_right", 760.0)),
		"waiting_for_serve": _is_waiting_for_serve(round_state),
		"player_serves": _does_player_serve(round_state),
		"boss_serve_timer": _get_round_snapshot_float(round_state, "serve_timer", 0.0),
		"boss_serve_target_delay": _get_round_snapshot_float(round_state, "serve_delay", 1.0),
		"player_pos": _get_owner_vector2(owner, "player_pos", Vector2.ZERO),
		"player_paddle_width": PADDLE_WIDTH,
		"ball_pos": _get_dictionary_vector2(phantom_ball_context, "ball_pos", real_ball_pos),
		"ball_vel": _get_dictionary_vector2(phantom_ball_context, "ball_vel", real_ball_vel),
		"void_phantom_deception_active": bool(phantom_ball_context.get("void_phantom_deception_active", false)),
		"void_phantom_reveal_dash_pending": _is_void_phantom_reveal_dash_pending(registry),
		"ball_impact_boost": float(phantom_ball_context.get("ball_impact_boost", _get_owner_value(owner, "ball_impact_boost", 1.0))),
		"ball_boost_decay_rate": float(phantom_ball_context.get("ball_boost_decay_rate", _get_owner_value(owner, "ball_boost_decay_rate", 0.975))),
		"ball_min_boost": float(phantom_ball_context.get("ball_min_boost", _get_owner_value(owner, "ball_min_boost", 0.70))),
		"prediction_play_left": float(phantom_ball_context.get("prediction_play_left", PLAY_LEFT)),
		"prediction_play_right": float(phantom_ball_context.get("prediction_play_right", PLAY_RIGHT)),
		"prediction_reflect_velocity": bool(phantom_ball_context.get("prediction_reflect_velocity", false)),
		"ball_size": BALL_SIZE,
		"boss_y": BOSS_Y,
		"boss_hitbox_height": max(1.0, float(_get_owner_value(owner, "boss_hitbox_height", BOSS_HITBOX_HEIGHT))),
		"lingpet_star_coil_boss_slow_active": bool(_get_owner_value(owner, "lingpet_star_coil_boss_slow_active", false)),
		"lingpet_star_coil_boss_slow_multiplier": float(_get_owner_value(owner, "lingpet_star_coil_boss_slow_multiplier", 1.0)),
		"lingpet_star_coil_block_boss_dash": bool(_get_owner_value(owner, "lingpet_star_coil_block_boss_dash", false)),
		"lingpet_dwarf_magic_boss_slow_active": bool(_get_owner_value(owner, "lingpet_dwarf_magic_boss_slow_active", false)),
		"lingpet_dwarf_magic_boss_slow_multiplier": float(_get_owner_value(owner, "lingpet_dwarf_magic_boss_slow_multiplier", 1.0)),
		"hitbox_padding": HITBOX_PADDING,
		"power_smashing_parabola_active": power_state != null and power_state.has_method("is_parabola_active") and power_state.is_parabola_active(),
		"power_smashing_combo_consumed": int(power_state.get_combo_consumed()) if power_state != null and power_state.has_method("get_combo_consumed") else 0,
		"audio": _get_instance(registry, "game_audio"),
	}


func _merge_shared_context(context: Dictionary, registry: Object, character_type: String) -> void:
	for key in [
		"active_item_runtime",
		"mythic_item_runtime",
		"lingpet_egg_runtime",
	]:
		var source: Object = _get_instance(registry, key)
		if source != null and source.has_method("get_boss_ai_context"):
			context.merge(source.get_boss_ai_context(), true)
	if _is_smasher(character_type):
		var plasma_state: Object = _get_instance(registry, "smasher_plasma_state")
		if plasma_state != null and plasma_state.has_method("get_boss_ai_context"):
			context.merge(plasma_state.get_boss_ai_context(), true)
	var status_effect_state: Object = _get_instance(registry, "status_effect_state")
	if status_effect_state != null and status_effect_state.has_method("get_boss_ai_context"):
		context.merge(status_effect_state.get_boss_ai_context(), true)


func _merge_stage_context(context: Dictionary, registry: Object, current_stage: int) -> void:
	if current_stage == 1:
		if _normalize_stage1_boss_variant(context.get("stage1_boss_variant", "dalji")) != "dalji":
			return
		var whip_state: Object = _get_instance(registry, "stage1_dalji_whip_skill_state")
		if whip_state != null and whip_state.has_method("get_ai_context"):
			context.merge(whip_state.get_ai_context(), true)
		var spinning_top_state: Object = _get_instance(registry, "stage1_dalji_spinning_top_skill_state")
		if spinning_top_state != null and spinning_top_state.has_method("get_ai_context"):
			context.merge(spinning_top_state.get_ai_context(), true)
		return
	if current_stage == 3:
		var stage3_skill_state: Object = _get_instance(registry, "stage3_boss_skill_state")
		if stage3_skill_state != null and stage3_skill_state.has_method("get_boss_ai_context"):
			context.merge(stage3_skill_state.get_boss_ai_context(), true)
		return
	if current_stage == 5:
		var stage5_hongryun_state: Object = _get_instance(registry, "stage5_hongryun_state")
		if stage5_hongryun_state != null and stage5_hongryun_state.has_method("get_boss_ai_context"):
			context.merge(stage5_hongryun_state.get_boss_ai_context(), true)
		return
	if current_stage == 6:
		var stage6_tetriser_state: Object = _get_instance(registry, "stage6_tetriser_state")
		if stage6_tetriser_state != null and stage6_tetriser_state.has_method("get_boss_ai_context"):
			context.merge(stage6_tetriser_state.get_boss_ai_context(), true)
		return
	if current_stage == 7:
		var stage7_akamu_state: Object = _get_instance(registry, "stage7_akamu_state")
		if stage7_akamu_state != null and stage7_akamu_state.has_method("get_boss_ai_context"):
			context.merge(stage7_akamu_state.get_boss_ai_context(), true)
		return
	if current_stage == 8:
		var stage8_minotaur_state: Object = _get_instance(registry, "stage8_minotaur_state")
		if stage8_minotaur_state != null and stage8_minotaur_state.has_method("get_boss_ai_context"):
			context.merge(stage8_minotaur_state.get_boss_ai_context(), true)
		return
	if current_stage != 2:
		return
	var stage_background: Object = _get_stage_instance(registry, current_stage, "stage_background", "stage2_pillar_background")
	var stage2_skill_state: Object = _get_instance(registry, "stage2_boss_skill_state")
	if stage2_skill_state != null and stage2_skill_state.has_method("get_boss_ai_context"):
		context.merge(stage2_skill_state.get_boss_ai_context(stage_background), true)
	elif stage_background != null and stage_background.has_method("get_boss_ai_context"):
		context.merge(stage_background.get_boss_ai_context(), true)
	var monkey_event: Object = _get_instance(registry, "stage2_monkey_banana_event")
	if monkey_event != null and monkey_event.has_method("get_boss_ai_context"):
		context.merge(monkey_event.get_boss_ai_context(), true)


func _merge_character_context(context: Dictionary, registry: Object, character_type: String) -> void:
	if not character_runtime.is_viper(character_type):
		return
	var viper_skill_runtime: Object = _get_instance(registry, "viper_skill_runtime")
	if viper_skill_runtime != null and viper_skill_runtime.has_method("get_boss_ai_context"):
		context.merge(viper_skill_runtime.get_boss_ai_context(), true)


func _is_smasher(character_type: String) -> bool:
	return character_type == PlayerCharacterRuntime.SMASHER


func _get_boss_paddle_width(owner: Object, ai_mode: String) -> float:
	var league_width: float = BOSS_PADDLE_WIDTH * _get_boss_paddle_scale(ai_mode)
	var owner_width: float = float(_get_owner_value(owner, "boss_paddle_width", league_width))
	if _normalize_league_mode(ai_mode) in ["limit", "mythic"]:
		return max(1.0, max(owner_width, league_width))
	return max(1.0, owner_width)


func _get_boss_paddle_scale(ai_mode: String) -> float:
	match _normalize_league_mode(ai_mode):
		"mythic":
			return MYTHIC_BOSS_PADDLE_SCALE
		"limit":
			return LIMIT_BOSS_PADDLE_SCALE
		_:
			return 1.0


func _get_ghost_shot_read_failure_chance(ai_mode: String) -> float:
	match _normalize_league_mode(ai_mode):
		"junior":
			return JUNIOR_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE
		"limit":
			return LIMIT_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE
		"mythic":
			return MYTHIC_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE
		_:
			return CHAMPION_BOSS_GHOST_SHOT_READ_FAILURE_CHANCE


func _get_stage_boss_mistake_chance(current_stage: int, ai_mode: String) -> float:
	var normalized_mode: String = _normalize_league_mode(ai_mode)
	if normalized_mode == "junior":
		return _get_junior_stage_boss_mistake_chance(current_stage)
	if normalized_mode == "mythic":
		return _get_mythic_stage_boss_mistake_chance(current_stage)
	if current_stage == 2:
		return STAGE2_BOSS_MISTAKE_CHANCE
	if current_stage == 3:
		return STAGE3_MENHERA_MISTAKE_CHANCE
	if current_stage == 4:
		return STAGE4_PONK_MISTAKE_CHANCE
	return DEFAULT_BOSS_MISTAKE_CHANCE


func _build_boss_mistake_profile(current_stage: int, ai_mode: String) -> Dictionary:
	var normalized_mode: String = _normalize_league_mode(ai_mode)
	if normalized_mode == "mythic":
		return {
			"boss_mistake_chance": _get_mythic_stage_boss_mistake_chance(current_stage),
			"boss_mistake_error_min": MYTHIC_BOSS_MISTAKE_ERROR_MIN,
			"boss_mistake_error_max": MYTHIC_BOSS_MISTAKE_ERROR_MAX,
			"boss_mistake_speed_scale": MYTHIC_BOSS_MISTAKE_SPEED_SCALE,
			"boss_kick_read_failure_chance": MYTHIC_BOSS_KICK_READ_FAILURE_CHANCE,
			"boss_kick_read_failure_chain_bonus": BOSS_KICK_READ_FAILURE_CHAIN_BONUS,
		}
	if normalized_mode == "limit":
		return {
			"boss_mistake_chance": LIMIT_BOSS_MISTAKE_CHANCE,
			"boss_mistake_error_min": LIMIT_BOSS_MISTAKE_ERROR_MIN,
			"boss_mistake_error_max": LIMIT_BOSS_MISTAKE_ERROR_MAX,
			"boss_mistake_speed_scale": LIMIT_BOSS_MISTAKE_SPEED_SCALE,
			"boss_kick_read_failure_chance": LIMIT_BOSS_KICK_READ_FAILURE_CHANCE,
			"boss_kick_read_failure_chain_bonus": BOSS_KICK_READ_FAILURE_CHAIN_BONUS,
		}
	# 주니어 / 챔피언은 일반 실수율(15~20% / 7~10%)과 오차폭(78~140px)이 이미
	# 미스 임계를 넘겨서 킥이 통한다 — 별도 판정 없음(0.0).
	return {
		"boss_mistake_chance": _get_stage_boss_mistake_chance(current_stage, ai_mode),
		"boss_mistake_error_min": DEFAULT_BOSS_MISTAKE_ERROR_MIN,
		"boss_mistake_error_max": DEFAULT_BOSS_MISTAKE_ERROR_MAX,
		"boss_mistake_speed_scale": DEFAULT_BOSS_MISTAKE_SPEED_SCALE,
		"boss_kick_read_failure_chance": 0.0,
		"boss_kick_read_failure_chain_bonus": 0.0,
	}


func _get_mythic_stage_boss_mistake_chance(current_stage: int) -> float:
	var stage_offset: int = _get_stage_offset(current_stage)
	return clamp(
		MYTHIC_BOSS_MISTAKE_BASE_CHANCE - float(stage_offset) * MYTHIC_BOSS_MISTAKE_STAGE_RATE,
		MYTHIC_BOSS_MISTAKE_MIN_CHANCE,
		1.0
	)


func _get_junior_stage_boss_mistake_chance(current_stage: int) -> float:
	if current_stage == 1:
		return JUNIOR_STAGE1_DALJI_BOSS_MISTAKE_CHANCE
	var stage_offset: int = _get_stage_offset(current_stage)
	return clamp(
		JUNIOR_DEFAULT_BOSS_MISTAKE_CHANCE - float(stage_offset) * JUNIOR_BOSS_MISTAKE_STAGE_RATE,
		0.0,
		1.0
	)


func _build_boss_movement_profile(owner: Object, current_stage: int, ai_mode: String) -> Dictionary:
	var stage_multiplier: float = _get_boss_stage_speed_multiplier(current_stage)
	var league_multiplier: float = _get_boss_league_movement_multiplier(ai_mode)
	var variant_multiplier: float = _get_boss_variant_movement_multiplier(owner, current_stage)
	return {
		"boss_stage_speed_multiplier": stage_multiplier,
		"boss_league_movement_multiplier": league_multiplier,
		"boss_max_speed": BASE_BOSS_MAX_SPEED * stage_multiplier * league_multiplier * variant_multiplier,
		"boss_movement_accel": BASE_BOSS_ACCEL * CHAMPION_BOSS_SPEED_MULTIPLIER * stage_multiplier * league_multiplier * variant_multiplier,
		"boss_movement_decel": BASE_BOSS_DECEL * CHAMPION_BOSS_SPEED_MULTIPLIER * stage_multiplier * league_multiplier * variant_multiplier,
		"boss_movement_max_speed": BASE_BOSS_MAX_SPEED * CHAMPION_BOSS_SPEED_MULTIPLIER * stage_multiplier * league_multiplier * variant_multiplier,
	}


func _get_boss_variant_movement_multiplier(owner: Object, current_stage: int) -> float:
	var fallback_variant: String = StageBossVariantCatalog.get_default_variant(current_stage)
	var owner_key := "stage1_boss_variant" if current_stage == 1 else "stage_boss_variant"
	var active_variant: Variant = _get_owner_value(owner, owner_key, fallback_variant)
	var entry: Dictionary = StageBossVariantCatalog.get_entry(current_stage, active_variant)
	return maxf(0.0, float(entry.get("boss_movement_scale", 1.0)))


func _get_boss_league_movement_multiplier(ai_mode: String) -> float:
	var normalized_mode: String = _normalize_league_mode(ai_mode)
	if normalized_mode == "junior":
		return JUNIOR_BOSS_MOVEMENT_MULTIPLIER
	if normalized_mode == "limit":
		return LIMIT_BOSS_MOVEMENT_MULTIPLIER
	if normalized_mode == "mythic":
		return MYTHIC_BOSS_MOVEMENT_MULTIPLIER
	return 1.0


func _get_boss_dash_max_tokens(ai_mode: String, current_stage: int) -> int:
	if _normalize_league_mode(ai_mode) == "mythic":
		if current_stage >= 5:
			return MYTHIC_STAGE5_BOSS_DASH_MAX_TOKENS
		return MYTHIC_BOSS_DASH_MAX_TOKENS
	return DEFAULT_BOSS_DASH_MAX_TOKENS


func _get_boss_dash_trigger_chance(ai_mode: String) -> float:
	match _normalize_league_mode(ai_mode):
		"mythic":
			return MYTHIC_BOSS_DASH_TRIGGER_CHANCE
		"limit":
			return LIMIT_BOSS_DASH_TRIGGER_CHANCE
		_:
			return DEFAULT_BOSS_DASH_TRIGGER_CHANCE


func _get_boss_dash_chain_trigger_chance(ai_mode: String) -> float:
	return _get_boss_dash_trigger_chance(ai_mode)


func _is_boss_dash_chain_enabled(ai_mode: String, current_stage: int) -> bool:
	return _get_boss_dash_max_tokens(ai_mode, current_stage) > 1


func _normalize_league_mode(ai_mode: String) -> String:
	return BattleSceneConfig.normalize_league_mode(ai_mode)


func _normalize_stage1_boss_variant(value: Variant) -> String:
	var variant: String = str(value).strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	return "dalji"


func _build_boss_dash_profile(current_stage: int) -> Dictionary:
	var stage_offset: int = _get_stage_offset(current_stage)
	var distance_multiplier: float = 1.0 + float(stage_offset) * BOSS_DASH_DISTANCE_STAGE_RATE
	var cooldown_multiplier: float = max(BOSS_DASH_COOLDOWN_MIN_MULTIPLIER, 1.0 - float(stage_offset) * BOSS_DASH_COOLDOWN_STAGE_RATE)
	return {
		"boss_dash_stage_distance_multiplier": distance_multiplier,
		"boss_dash_stage_cooldown_multiplier": cooldown_multiplier,
		"boss_dash_max_distance": BASE_BOSS_DASH_MAX_DISTANCE * distance_multiplier,
		"boss_dash_cooldown_min_seconds": BASE_BOSS_DASH_COOLDOWN_MIN_SECONDS * cooldown_multiplier,
		"boss_dash_cooldown_max_seconds": BASE_BOSS_DASH_COOLDOWN_MAX_SECONDS * cooldown_multiplier,
	}


func _get_boss_stage_speed_multiplier(current_stage: int) -> float:
	var stage_offset: int = _get_stage_offset(current_stage)
	return 1.0 + min(float(stage_offset) * BOSS_STAGE_SPEED_RATE, BOSS_STAGE_SPEED_CAP)


func _get_stage_offset(current_stage: int) -> int:
	if current_stage == 50:
		return 0
	return max(0, current_stage - 1)


func _is_boss_dash_enabled(current_stage: int) -> bool:
	return current_stage != 50


func _is_waiting_for_serve(round_state: Object) -> bool:
	if round_state == null or not round_state.has_method("is_waiting_for_serve"):
		return true
	return bool(round_state.is_waiting_for_serve())


func _does_player_serve(round_state: Object) -> bool:
	if round_state == null or not round_state.has_method("does_player_serve"):
		return true
	return bool(round_state.does_player_serve())


func _get_round_snapshot_float(round_state: Object, key: String, fallback: float) -> float:
	if round_state == null or not round_state.has_method("get_snapshot"):
		return fallback
	var snapshot: Variant = round_state.get_snapshot()
	if snapshot is Dictionary:
		return float(snapshot.get(key, fallback))
	return fallback


func _get_stage_instance(registry: Object, current_stage: int, role: String, fallback_key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	var router: Object = registry.get_instance("stage_runtime_router")
	if router != null and router.has_method("get_instance"):
		var routed: Object = router.get_instance(registry, current_stage, role)
		if routed != null:
			return routed
	return registry.get_instance(fallback_key)


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or key == "" or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _get_void_phantom_deception_context(registry: Object, real_ball_pos: Vector2, real_ball_vel: Vector2) -> Dictionary:
	# 하강 전환 프레임 stale-lock 가드: 물리 프레임 순서가 boss AI → ball update
	# 라서, 보스 반사로 공이 하강 전환한 그 프레임의 락 해제는 '다음' ball tick
	# 에서야 일어난다. 실 공이 이미 하강 중이면 peek 결과와 무관하게 즉시 진짜
	# 공으로 폴백해 stale 환영을 한 틱 더 추적하는 것을 차단한다(하강 중 기만
	# 없음은 설계 계약이기도 하다).
	if real_ball_vel.y >= 0.0:
		return {
			"ball_pos": real_ball_pos,
			"ball_vel": real_ball_vel,
		}
	var void_phantom_state: Object = _get_cached_instance(registry, "smasher_void_phantom_state")
	if void_phantom_state == null or not void_phantom_state.has_method("peek_deception_ball_context"):
		return {
			"ball_pos": real_ball_pos,
			"ball_vel": real_ball_vel,
		}
	var peek: Variant = void_phantom_state.peek_deception_ball_context()
	if not (peek is Dictionary):
		return {
			"ball_pos": real_ball_pos,
			"ball_vel": real_ball_vel,
		}
	var peek_context: Dictionary = peek
	if not bool(peek_context.get("active", false)):
		return {
			"ball_pos": real_ball_pos,
			"ball_vel": real_ball_vel,
		}
	return {
		"ball_pos": _get_dictionary_vector2(peek_context, "ball_pos", real_ball_pos),
		"ball_vel": _get_dictionary_vector2(peek_context, "ball_vel", real_ball_vel),
		"void_phantom_deception_active": true,
		# 환영 운동 모델 = raw velocity(부스트/감쇠 없음) + 시각 여백 벽
		# 반사. 예측이 실 공 모델(0..760 벽 + impact boost/decay)을 그대로
		# 쓰면 벽 반사 후 목표 x가 최대 ~53px 어긋난다 — 기만 프레임에는
		# 부스트 계약을 무력화하고 환영 전용 예측 벽 경계를 싣는다.
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 1.0,
		"ball_min_boost": 1.0,
		"prediction_play_left": SmasherVoidPhantomState.DECOY_WALL_MARGIN,
		"prediction_play_right": WIDTH - SmasherVoidPhantomState.DECOY_WALL_MARGIN,
		"prediction_reflect_velocity": true,
	}


# 허공환영 간파 직후의 반응 대쉬 창. ⚠️non-instantiating peek 로만 읽는다 —
# 매 물리 프레임 도는 컨텍스트 빌드에서 모듈을 콜드 생성하면 그 프레임이 통째로
# 히치한다(핫패스 lazy-init 트랩).
func _is_void_phantom_reveal_dash_pending(registry: Object) -> bool:
	var state: Object = _get_cached_instance(registry, "smasher_void_phantom_state")
	return (
		state != null
		and state.has_method("peek_reveal_dash_window_active")
		and bool(state.peek_reveal_dash_window_active())
	)


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or key == "" or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _get_dictionary_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	return BattleSceneOwnerReader.get_value(owner, key, fallback)


func _get_owner_vector2(owner: Object, key: String, fallback: Vector2) -> Vector2:
	return BattleSceneOwnerReader.get_vector2(owner, key, fallback)

extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")


const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const RuntimePerkVisualPartCatalog := preload("res://scripts/characters/runtime_perk_visual_part_catalog.gd")
const EventCombatPresentationLookup := preload("res://scripts/tower_ascent/tower_event_combat_presentation_lookup.gd")

const WIDTH := 760.0
const HEIGHT := 750.0
const PLAY_LEFT := 0.0
const PLAY_RIGHT := WIDTH
const BALL_SIZE := 28.6
const BALL_VISUAL_SCALE := 1.575
const BALL_RENDER_RADIUS := 16.9 * BALL_VISUAL_SCALE
const DRIVE_TEXT_DURATION_FRAMES := 30.0
const POWER_SMASH_TEXT_DURATION_FRAMES := 48.0
const PADDLE_WIDTH := 155.0
const PADDLE_HEIGHT := 50.0
const PLAYER_Y := PlayfieldWidthPolicy.DEFAULT_PLAYER_LANE_Y
const BOSS_Y := PlayfieldWidthPolicy.DEFAULT_BOSS_LANE_Y
const BOSS_PADDLE_WIDTH := 100.0
const BOSS_PADDLE_HEIGHT := 40.0
const BOSS_HITBOX_HEIGHT := BOSS_PADDLE_HEIGHT

var character_runtime: Object = PlayerCharacterRuntime.new()


func build(owner: Object, shake_offset: Vector2, registry) -> Dictionary:
	var current_msec: int = Time.get_ticks_msec()
	var selected_character_type: String = character_runtime.normalize(_get_owner_value(owner, "selected_character_type", PlayerCharacterRuntime.SMASHER))
	var player_paddle_width: float = max(1.0, float(_get_owner_value(owner, "player_paddle_width", PADDLE_WIDTH)))
	var player_paddle_height: float = max(1.0, float(_get_owner_value(owner, "player_paddle_height", PADDLE_HEIGHT)))
	var runtime_paddle_base_width: float = max(1.0, float(_get_owner_value(owner, "runtime_paddle_base_width", player_paddle_width)))
	var runtime_player_paddle_scale: float = max(0.1, float(_get_owner_value(owner, "player_paddle_scale", player_paddle_width / PADDLE_WIDTH)))
	var player_paddle_visual_scale_override: float = float(_get_owner_value(owner, "player_paddle_visual_scale_override", -1.0))
	var boss_paddle_width: float = max(1.0, float(_get_owner_value(owner, "boss_paddle_width", BOSS_PADDLE_WIDTH)))
	var boss_hitbox_height: float = max(1.0, float(_get_owner_value(owner, "boss_hitbox_height", BOSS_HITBOX_HEIGHT)))
	var ball_size: float = maxf(4.0, float(_get_owner_value(owner, "ball_size", BALL_SIZE)))
	var player_paddle_scale: float = _resolve_player_visual_paddle_scale(
		runtime_player_paddle_scale,
		player_paddle_visual_scale_override,
		runtime_paddle_base_width
	)
	var layout: Dictionary = _build_game_layout(owner, registry, PlayfieldWidthPolicy.get_width(owner), HEIGHT)
	var dash_snapshot: Dictionary = _get_dash_snapshot(registry)
	var viper_knockback_overlay_active: bool = bool(_get_owner_value(owner, "viper_knockback_overlay_active", false))
	var viper_jetpack_active: bool = false
	var viper_jetpack_airborne: bool = false
	var viper_air_strike_flash_timer: float = 0.0
	if selected_character_type == PlayerCharacterRuntime.VIPER:
		var viper_skill_runtime: Object = registry.get_instance("viper_skill_runtime") if registry != null and registry.has_method("get_instance") else null
		if viper_skill_runtime != null and viper_skill_runtime.has_method("is_kick_skill_knockback_ball_active"):
			viper_knockback_overlay_active = viper_knockback_overlay_active or bool(viper_skill_runtime.is_kick_skill_knockback_ball_active())
		var viper_jetpack_state: Object = registry.get_instance("viper_jetpack_state") if registry != null and registry.has_method("get_instance") else null
		if viper_jetpack_state != null:
			if "active" in viper_jetpack_state:
				viper_jetpack_active = bool(viper_jetpack_state.active)
			if viper_jetpack_state.has_method("is_airborne"):
				viper_jetpack_airborne = bool(viper_jetpack_state.is_airborne(0.1))
			if "air_strike_flash_timer" in viper_jetpack_state:
				viper_air_strike_flash_timer = float(viper_jetpack_state.air_strike_flash_timer)
	var context := {
		"boss_soul_ascension_hidden": bool(_get_owner_value(owner, "boss_soul_ascension_hidden", false)),
		"shake_offset": shake_offset,
		"current_msec": current_msec,
		"width": PlayfieldWidthPolicy.get_width(owner),
		"height": HEIGHT,
		"game_offset": _get_layout_vector2(layout, "game_offset", Vector2.ZERO),
		"game_size": _get_layout_vector2(layout, "game_size", Vector2(PlayfieldWidthPolicy.get_width(owner), HEIGHT)),
		"render_scale": max(0.001, float(layout.get("render_scale", 1.0))),
		"selected_character_type": selected_character_type,
		"selected_character_name": str(_get_owner_value(owner, "selected_character_name", "")),
		"current_stage": int(_get_owner_value(owner, "current_stage", 1)),
		"stage1_boss_variant": str(_get_owner_value(owner, "stage1_boss_variant", "dalji")),
		"stage_boss_variant": str(_get_owner_value(owner, "stage_boss_variant", "")),
		"enraged_boss_active": bool(_get_owner_value(owner, "enraged_boss_active", false)),
		# 탑 분노 전투 시작 변신(round_flow_state): 인트로 동안 무장(보스 평상 모습), 인트로 뒤 진행도 0~1(아니면 -1).
		"boss_enraged_transformation_armed": _is_enraged_transformation_armed(registry),
		"boss_enraged_transformation_progress": _get_enraged_transformation_progress(registry),
		# 경화수월 반전(스테이지3 앨리스): 직접 부착 노드 호스트(총기·오딘의 눈)가 자기 반전을 걸 때 읽는다.
		"stage3_alice_mirror_active": bool(_get_owner_value(owner, "stage3_alice_mirror_active", false)),
		"weather_type": str(_get_owner_value(owner, "weather_type", "")),
		"weather_active": bool(_get_owner_value(owner, "weather_event_active", false)),
		"weather_event_active": bool(_get_owner_value(owner, "weather_event_active", false)),
		"weather_event_context": _get_owner_dict(owner, "weather_event_context"),
		"play_left": PLAY_LEFT,
		"play_right": PlayfieldWidthPolicy.get_width(owner),
		"dash_snapshot": dash_snapshot,
		"textures": _get_owner_dict(owner, "battle_textures"),
		"skill_icons": _get_owner_dict(owner, character_runtime.get_skill_icon_texture_key(selected_character_type)),
		"player_customization_overlays_enabled": bool(_get_owner_value(owner, "player_customization_overlays_enabled", true)),
		"player_customization_debug_overlay_enabled": bool(_get_owner_value(owner, "player_customization_debug_overlay_enabled", false)),
		"player_customization_overlay_slots": _get_owner_dict(owner, "player_customization_overlay_slots"),
		"player_customization_overlay_textures": _get_owner_dict(owner, "player_customization_overlay_textures"),
		# Socket-composition pilot: project the gating perks' owned levels to
		# scalars / a bounded manifest dict so renderers never touch the raw
		# perk dict (or its display projection) on the draw path.
		"player_socket_glow_perk_level": int(_get_owner_dict(owner, "runtime_perk_levels").get("common_swiftness", 0)),
		"player_perk_visual_part_levels": RuntimePerkVisualPartCatalog.project_owned_levels(_get_owner_dict(owner, "runtime_perk_levels")),
		"player_socket_debug_overlay_enabled": bool(_get_owner_value(owner, "player_socket_debug_overlay_enabled", false)),
		"player_mount_rider_lift_px": _get_mount_rider_lift(registry),
		"player_mount_topdown_active": _is_mount_topdown_active(registry),
		"player_mount_rider_seated": _get_mount_rider_seated_payload(registry),
		"player_pos": _get_owner_vector2(owner, "player_pos", Vector2.ZERO),
		"player_speed": float(_get_owner_value(owner, "player_speed", 0.0)),
		"player_paddle_size": Vector2(player_paddle_width, player_paddle_height),
		"player_paddle_scale": player_paddle_scale,
		"boss_pos": _get_owner_vector2(owner, "boss_pos", Vector2.ZERO),
		"boss_pos_prev": _get_owner_vector2(owner, "boss_pos_prev", _get_owner_vector2(owner, "boss_pos", Vector2.ZERO)),
		"boss_interp_last_physics_usec": int(_get_owner_value(owner, "boss_interp_last_physics_usec", 0)),
		"boss_render_interpolation_enabled": bool(_get_owner_value(owner, "boss_render_interpolation_enabled", true)),
		"boss_paddle_size": Vector2(boss_paddle_width, boss_hitbox_height),
		"boss_hitbox_height": boss_hitbox_height,
		# Lingpet 난쟁이마술: centered render shrink. boss_paddle_size stays full so
		# the sprite center (boss_pos.x + boss_paddle_size.x*0.5) does not drift; the
		# actor context scales boss_sprite_draw_size by this around that center.
		"boss_paddle_shrink_scale": (
			clampf(float(_get_owner_value(owner, "lingpet_dwarf_magic_shrink_scale", 1.0)), 0.2, 1.0)
			if bool(_get_owner_value(owner, "lingpet_dwarf_magic_shrink_active", false))
			else 1.0
		),
		"boss_max_health": max(0, int(_get_owner_value(owner, "boss_max_health", 0))),
		"boss_current_health": max(0, int(_get_owner_value(owner, "boss_current_health", 0))),
		"boss_health_damage_units": max(0, int(_get_owner_value(owner, "boss_health_damage_units", 0))),
		"boss_last_damage_source": str(_get_owner_value(owner, "boss_last_damage_source", "")),
		"boss_defeated_by_health": bool(_get_owner_value(owner, "boss_defeated_by_health", false)),
		"ball_active": bool(_get_owner_value(owner, "ball_active", false)),
		"ball_pos": _get_owner_vector2(owner, "ball_pos", Vector2.ZERO),
		"ball_pos_prev": _get_owner_vector2(owner, "ball_pos_prev", _get_owner_vector2(owner, "ball_pos", Vector2.ZERO)),
		"ball_interp_reset_requested": bool(_get_owner_value(owner, "ball_interp_reset_requested", false)),
		"ball_interp_last_physics_usec": int(_get_owner_value(owner, "ball_interp_last_physics_usec", 0)),
		"ball_render_interpolation_enabled": bool(_get_owner_value(owner, "ball_render_interpolation_enabled", true)),
		"ball_vel": _get_owner_vector2(owner, "ball_vel", Vector2.ZERO),
		"perk_fusion_overload_speed_cap": float(_get_owner_value(owner, "perk_fusion_overload_speed_cap", 0.0)),
		"stage3_kuromi_ball_hidden": bool(_get_owner_value(owner, "stage3_kuromi_ball_hidden", false)),
		# WG-S1 건곤환문 포탈 포획 중 공은 화면에서 사라진다. 소유자 상태를 직접 질의하므로(owner 플래그
		# 아님) 라운드/매치 리셋으로 상태가 지워지면 공도 같은 프레임에 다시 보인다.
		"warp_gate_ball_captured": _is_warp_gate_ball_captured(registry, selected_character_type),
		"ball_size": ball_size,
		"ball_visual_type": str(_get_owner_value(owner, "ball_visual_type", "energy")),
		"bomb_ball_loaded": bool(_get_owner_value(owner, "bomb_ball_loaded", false)),
		"poisoned_ball_overlay_active": bool(_get_owner_value(owner, "poisoned_ball_overlay_active", false)),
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
		"blacksmith_umbrella_swing_direction": int(_get_owner_value(owner, "blacksmith_umbrella_swing_direction", 0)),
		"blacksmith_umbrella_swing_timer": float(_get_owner_value(owner, "blacksmith_umbrella_swing_timer", 0.0)),
		"blacksmith_umbrella_gauge": int(_get_owner_value(owner, "blacksmith_umbrella_gauge", 5)),
		"blacksmith_umbrella_gauge_max": int(_get_owner_value(owner, "blacksmith_umbrella_gauge_max", 5)),
		"blacksmith_umbrella_gauge_gain": float(_get_owner_value(owner, "blacksmith_umbrella_gauge_gain", 60.0)),
		"blacksmith_umbrella_damage_flash_timer": float(_get_owner_value(owner, "blacksmith_umbrella_damage_flash_timer", 0.0)),
		"blacksmith_umbrella_hit_pulse_timer": float(_get_owner_value(owner, "blacksmith_umbrella_hit_pulse_timer", 0.0)),
		"viper_knockback_overlay_active": viper_knockback_overlay_active,
		"viper_jetpack_active": viper_jetpack_active,
		"viper_jetpack_airborne": viper_jetpack_airborne,
		"viper_air_strike_flash_timer": viper_air_strike_flash_timer,
		"boost_charging_active": bool(dash_snapshot.get("boost_charging_active", _get_owner_value(owner, "boost_charging_active", false))),
		"drive_ball_active": bool(_get_owner_value(owner, "drive_ball_active", false)),
		"player_y": PlayfieldWidthPolicy.get_player_y(owner),
		"player_floor_y": PlayfieldWidthPolicy.get_player_lane_y(PlayfieldWidthPolicy.get_width(owner), player_paddle_height),
		"boss_y": PlayfieldWidthPolicy.get_boss_y(owner),
		"player_paddle_width": player_paddle_width,
		"boss_paddle_width": boss_paddle_width,
		"ball_render_radius": BALL_RENDER_RADIUS * ball_size / BALL_SIZE,
		"special_gauge": float(_get_owner_value(owner, "special_gauge", 0.0)),
		"drive_text_timer_frames": float(_get_owner_value(owner, "drive_text_timer_frames", 0.0)),
		"drive_text_duration_frames": DRIVE_TEXT_DURATION_FRAMES,
		"power_smash_text_duration_frames": POWER_SMASH_TEXT_DURATION_FRAMES,
	}
	_merge_blacksmith_thor_shield_state_context(context, selected_character_type, registry)
	_merge_blacksmith_turret_hammer_context(context, selected_character_type, registry)
	var encounter := _event_combat_encounter(registry)
	context["boss_display_name"] = str(encounter.get("display_name", ""))
	context["event_encounter_id"] = str(encounter.get("encounter_id", ""))
	return context


func _event_combat_encounter(registry: Object) -> Dictionary:
	# Draw must not create a flow owner. Its active encounter is the only
	# identity authority, including saved combat restored through batch A, and
	# it stays the event boss through the pending victory/defeat presentation
	# (soul ascension snapshots this same context).
	return EventCombatPresentationLookup.encounter_from_registry(registry)


func _build_game_layout(owner: Object, registry, width: float, height: float) -> Dictionary:
	var view_size := Vector2(width, height)
	if owner != null and owner.has_method("get_viewport_rect"):
		view_size = owner.get_viewport_rect().size
	var layout_module: Object = registry.get_instance("battle_view_layout") if registry != null and registry.has_method("get_instance") else null
	if layout_module != null and layout_module.has_method("build_game_layout"):
		return layout_module.build_game_layout(view_size, width, height)
	return {
		"game_offset": Vector2.ZERO,
		"game_size": Vector2(width, height),
		"render_scale": 1.0,
	}


func _resolve_player_visual_paddle_scale(runtime_scale: float, visual_override: float, runtime_base_width: float) -> float:
	var safe_runtime_scale: float = maxf(0.1, runtime_scale)
	if visual_override <= 0.0:
		return safe_runtime_scale
	var base_scale: float = maxf(0.1, runtime_base_width / PADDLE_WIDTH)
	var dynamic_effect_scale: float = safe_runtime_scale / base_scale
	return maxf(0.1, visual_override * dynamic_effect_scale)


func _get_layout_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback


# 드로우 경로 lookup 전용 — 캐시된 인스턴스만 본다(콜드 생성 금지, GRT-003/042).
func _is_warp_gate_ball_captured(registry, selected_character_type: String) -> bool:
	if selected_character_type != PlayerCharacterRuntime.SMASHER:
		return false
	if registry == null or not registry.has_method("get_cached_instance"):
		return false
	var warp_gate_state: Object = registry.get_cached_instance("smasher_warp_gate_state")
	return warp_gate_state != null and warp_gate_state.has_method("is_ball_captured") and bool(warp_gate_state.is_ball_captured())


func _get_dash_snapshot(registry) -> Dictionary:
	var dash_state: Object = registry.get_instance("smasher_dash_state") if registry != null and registry.has_method("get_instance") else null
	if dash_state != null:
		return dash_state.get_snapshot()
	return _get_empty_dash_snapshot()


func _get_empty_dash_snapshot() -> Dictionary:
	return {
		"tokens": 0,
		"max_tokens": 1,
		"active": false,
		"direction": 0.0,
		"is_half": false,
		"recovering": false,
		"stun_timer": 0.0,
		"recovery_total_frames": 0.0,
		"recovery_progress": 1.0,
		"available_timer": 0.0,
		"charge_timer": 0.0,
		"recharge_frames": 300.0,
		"boost_charging_pending_dash_refund": false,
		"boost_charging_active": false,
		"boost_charging_timer": 0.0,
		"boost_charging_effect_timer": 0.0,
		"boost_charging_effect_duration": 12.0,
		"boost_charging_token_index": -1,
	}


func _merge_blacksmith_thor_shield_state_context(context: Dictionary, character_type: String, registry) -> void:
	if character_type != PlayerCharacterRuntime.BLACKSMITH:
		return
	var shield_state: Object = registry.get_instance("blacksmith_thor_shield_state") if registry != null and registry.has_method("get_instance") else null
	if shield_state == null or not shield_state.has_method("get_snapshot"):
		return
	var snapshot: Dictionary = shield_state.get_snapshot()
	for key in snapshot.keys():
		var key_name := str(key)
		if key_name.begins_with("blacksmith_umbrella") or key_name == "blacksmith_thor_shield_open_ratio":
			context[key_name] = snapshot[key]


# 벼리 화차 망치질 자세(2026-10-06): 공격 시트 칸·방향을 장면 문맥에 싣는다(배우 문맥이 렌더러로 옮긴다).
# 그리기 경로라 만들지 않고 캐시만 본다(화차 상태는 벼리 부트 예열이 만든다).
func _merge_blacksmith_turret_hammer_context(context: Dictionary, character_type: String, registry) -> void:
	if character_type != PlayerCharacterRuntime.BLACKSMITH:
		return
	var turret_state: Object = registry.get_cached_instance("blacksmith_turret_state") if registry != null and registry.has_method("get_cached_instance") else null
	if turret_state == null or not turret_state.has_method("get_hammer_pose"):
		return
	var pose: Dictionary = turret_state.get_hammer_pose()
	context["blacksmith_turret_hammer_active"] = bool(pose.get("active", false))
	context["blacksmith_turret_hammer_frame"] = int(pose.get("frame", 0))
	context["blacksmith_turret_hammer_side"] = int(pose.get("side", 1))


# S3-b §C-1: 탑다운 합성 활성 여부 — defer 스위치와 M 콜백 게이트가 읽는다.
# 비-인스턴스화 peek 전용.
func _is_mount_topdown_active(registry) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"):
		return false
	var lingpet_runtime: Object = registry.get_cached_instance("lingpet_egg_runtime")
	if lingpet_runtime == null or not lingpet_runtime.has_method("is_topdown_mount_composite_active"):
		return false
	return bool(lingpet_runtime.is_topdown_mount_composite_active())


# N(전환 또는 착석 라이더) 페이로드. egg가 보존한 readiness 객체와 현재 전환
# 프레임을 그대로 넘긴다. draw 경로에서는 리소스 캐시를 다시 조회하지 않는다.
func _get_mount_rider_seated_payload(registry) -> Dictionary:
	if registry == null or not registry.has_method("get_cached_instance"):
		return {}
	var lingpet_runtime: Object = registry.get_cached_instance("lingpet_egg_runtime")
	if (
		lingpet_runtime == null
		or not lingpet_runtime.has_method("is_topdown_mount_composite_active")
		or not bool(lingpet_runtime.is_topdown_mount_composite_active())
		or not lingpet_runtime.has_method("get_topdown_mount_rider_payload")
	):
		return {}
	var payload: Variant = lingpet_runtime.get_topdown_mount_rider_payload()
	return payload as Dictionary if payload is Dictionary else {}


# Non-instantiating peek (hot-path lazy init trap: the draw path must never
# cold-instantiate the lingpet runtime).
# 그리기 경로라 조회만 한다(GRT-003): 라운드 흐름 상태는 전투 부팅이 만든다.
func _is_enraged_transformation_armed(registry) -> bool:
	var round_state: Object = _peek_round_flow_state(registry)
	return round_state != null and round_state.has_method("is_enraged_transformation_armed") and bool(round_state.is_enraged_transformation_armed())


func _get_enraged_transformation_progress(registry) -> float:
	var round_state: Object = _peek_round_flow_state(registry)
	if round_state == null or not round_state.has_method("get_enraged_transformation_progress"):
		return -1.0
	return float(round_state.get_enraged_transformation_progress())


func _peek_round_flow_state(registry) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	return registry.get_cached_instance("round_flow_state")


func _get_mount_rider_lift(registry) -> float:
	if registry == null or not registry.has_method("get_cached_instance"):
		return 0.0
	var lingpet_runtime: Object = registry.get_cached_instance("lingpet_egg_runtime")
	if lingpet_runtime == null or not lingpet_runtime.has_method("get_mount_rider_lift_px"):
		return 0.0
	return float(lingpet_runtime.get_mount_rider_lift_px())


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	return BattleSceneOwnerReader.get_value(owner, key, fallback)


func _get_owner_vector2(owner: Object, key: String, fallback: Vector2) -> Vector2:
	return BattleSceneOwnerReader.get_vector2(owner, key, fallback)


func _get_owner_dict(owner: Object, key: String) -> Dictionary:
	return BattleSceneOwnerReader.get_dictionary(owner, key)

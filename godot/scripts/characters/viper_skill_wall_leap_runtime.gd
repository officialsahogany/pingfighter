extends RefCounted

const BossSlowTiers := preload("res://scripts/status/boss_slow_tiers.gd")
const BattleViperSpritePaths := preload("res://scripts/resources/battle_viper_sprite_paths.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ViperWallLeapBlastFxHost := preload("res://scripts/characters/viper_wall_leap_blast_fx_host.gd")

const SKILL_ID := "wall_leap_raid"
const STATE_IDLE := "idle"
const STATE_INFILTRATE_IN := "infiltrate_in"
const STATE_INFILTRATING := "infiltrating"
const STATE_SLASH := "slash"
const STATE_BLADE_FLIGHT := "blade_flight"
const STATE_FUSE := "fuse"
const STATE_RETURN := "return"

const ACTIVATION_COST := 180.0
const TWEEN_SECONDS := 0.22
const TWEEN_ARC_HEIGHT := 48.0
const FUSE_SECONDS := 0.70
const RMB_INPUT_LOCK_SECONDS := 0.25
const BALL_MOTION_MULTIPLIER := 0.50
const SLASH_FRAME_SECONDS := 0.032
const SLASH_FRAME_COUNT := 8
const WALK_FRAME_SECONDS := 0.10
const WALK_FRAME_COUNT := 8
const SLASH_IMPACT_FRAME := 3
const SLASH_ANIMATION_SECONDS := SLASH_FRAME_SECONDS * SLASH_FRAME_COUNT
const BLADE_SPEED_PER_FRAME := 14.0
const BLADE_MAX_RANGE_X := 360.0
const BLADE_SPAWN_FORWARD_OFFSET := 52.0
const BLADE_SPAWN_VERTICAL_OFFSET := 77.0
const INFILTRATION_VISUAL_MIN_Y := 118.0
const BLADE_BURST_SECONDS := 0.12
const BLADE_TRAIL_DRAW_SIZE := Vector2(176.0, 56.0)
const BLADE_BURST_DRAW_SIZE := Vector2(126.0, 96.0)
const BLADE_TRAIL_SOURCE_RECT := Rect2(0.0, 264.0, 954.0, 301.0)
const BLADE_BURST_SOURCE_RECT := Rect2(14.0, 96.0, 1007.0, 767.0)
const BLAST_RANGE_X := 50.0
const BLAST_SECONDARY_EXTRA_RANGE_X := 180.0
const BLAST_SECONDARY_RANGE_X := BLAST_RANGE_X + BLAST_SECONDARY_EXTRA_RANGE_X
const BLAST_SECONDARY_DELAY_SECONDS := 0.40
const BLAST_SECONDARY_VFX_SECONDS := 0.44
const BLAST_SECONDARY_Y_OFFSET := -14.0
const BLAST_SECONDARY_EMBER_COUNT := 14
const BLAST_SECONDARY_SHAKE_AMOUNT := 0.10
const BLAST_SECONDARY_SHAKE_HIT_INTENSITY := 5.6
const BLAST_SECONDARY_SHAKE_MISS_INTENSITY := 3.6
const BLAST_VFX_SECONDS := 0.46
const BLAST_SHARDS_TAIL_SECONDS := 0.78
const BLAST_SHAKE_AMOUNT := 0.12
const BLAST_SHAKE_HIT_INTENSITY := 7.0
const BLAST_SHAKE_MISS_INTENSITY := 5.2
const INFILTRATION_SPRITE_MODULATE := Color(0.76, 0.90, 1.0, 0.56)
const FUSE_BODY_RED_MODULATE := Color(1.72, 0.24, 0.10, 0.92)
const FUSE_BODY_WHITE_HOT_MODULATE := Color(2.05, 1.08, 0.48, 1.0)
const FUSE_BODY_WHITE_HOT_START_RATIO := 0.78
const FUSE_BODY_AURA_MIN_DIAMETER := 68.0
const FUSE_BODY_AURA_MAX_DIAMETER := 148.0
const BLAST_BODY_CORE_SECONDS := 0.16
const BLAST_BODY_VANISH_SECONDS := 0.075
const BLAST_BODY_REMATERIALIZE_SECONDS := 0.18
const SLOW_FRAMES := 300.0
const SLOW_MULTIPLIER := BossSlowTiers.MEDIUM
const STUN_FRAMES := 180.0
const KNOCKBACK_VELOCITY := 19.0
const KNOCKBACK_FRAMES := 18.0
const KNOCKBACK_DECAY := 0.88
const RETURN_COLLISION_COOLDOWN := 6.0

# 좌클릭 검기는 칼 휘두르기 시트(player_hit_variant "viper_slash")로 그린다. 기본 타격
# 시트(발차기)는 시트가 없을 때의 폴백이라 둘 다 프리웜한다.
const ATTACK_LEFT_SHEET_PATH := BattleViperSpritePaths.VIPER_PLAYER_SLASH_LEFT_SHEET_PATH
const ATTACK_RIGHT_SHEET_PATH := BattleViperSpritePaths.VIPER_PLAYER_SLASH_RIGHT_SHEET_PATH
const KICK_LEFT_SHEET_PATH := BattleViperSpritePaths.VIPER_PLAYER_ATTACK_LEFT_SHEET_PATH
const KICK_RIGHT_SHEET_PATH := BattleViperSpritePaths.VIPER_PLAYER_ATTACK_RIGHT_SHEET_PATH
const BLADE_TRAIL_TEXTURE_PATH := "res://assets/sprites/characters/viper/air_blade/viper_air_blade_trail_imagegen_v1.png"
const BLADE_BURST_TEXTURE_PATH := "res://assets/sprites/characters/viper/air_blade/viper_air_blade_slash_burst_imagegen_v1.png"
const PREWARM_PATHS := [
	ATTACK_LEFT_SHEET_PATH,
	ATTACK_RIGHT_SHEET_PATH,
	KICK_LEFT_SHEET_PATH,
	KICK_RIGHT_SHEET_PATH,
	BLADE_TRAIL_TEXTURE_PATH,
	BLADE_BURST_TEXTURE_PATH,
]

var state := STATE_IDLE
var elapsed_seconds := 0.0
var entry_pos := Vector2.ZERO
var current_pos := Vector2.ZERO
var tween_start_pos := Vector2.ZERO
var tween_target_pos := Vector2.ZERO
var facing_dir := 1
var lateral_motion_dir := 0
# 잠입 중 좌우 이동은 이 런타임이 current_pos 를 직접 움직이고 배틀 player_speed 는
# 0 으로 보고하므로, 공용 애니메이션 상태의 걷기 오도미터가 돌지 않아 걷기 시트
# 0 프레임이 미끄러져 보였다(사용자 지적 2026-09-20). 여기서 같은 규칙(이동 거리
# 기반, 멈추면 0 프레임)으로 걷기 프레임을 굴려 draw 컨텍스트에 싣는다.
var walk_odometer_px := 0.0
var walk_frame := 0
var slash_animation_elapsed_seconds := 0.0
var slash_presentation_active := false
var blade_active := false
var blade_pos := Vector2.ZERO
var blade_previous_pos := Vector2.ZERO
var blade_origin_player_center_x := 0.0
var blade_direction := 1
var blade_burst_active := false
var blade_burst_elapsed_seconds := 0.0
var blade_burst_pos := Vector2.ZERO
var blade_burst_direction := 1
var fuse_visual_center := Vector2.ZERO
var blast_vfx_active := false
var blast_vfx_elapsed_seconds := 0.0
var blast_vfx_origin := Vector2.ZERO
var blast_vfx_hit := false
var blast_vfx_hit_pos := Vector2.ZERO
var secondary_blast_pending := false
var secondary_blast_delay_elapsed_seconds := 0.0
var secondary_blast_center := Vector2.ZERO
var secondary_blast_primary_hit := false
var secondary_blast_vfx_active := false
var secondary_blast_vfx_elapsed_seconds := 0.0
var secondary_blast_vfx_origin := Vector2.ZERO
var secondary_blast_vfx_hit := false
var secondary_blast_vfx_hit_pos := Vector2.ZERO
var forced_return_reason := ""
# FUSE 큐가 폭발로 끝나기 전에 귀환하면 멈춰야 하므로, 이 런타임이 튼 큐가 아직 살아 있는지 기록한다.
var _fuse_sound_active := false
var last_action := ""
var last_action_hit := false
var last_committed_cost := 0.0
var _landing_cooldown_pending := false
var _return_sound_pending := false
var _asset_prewarm_step_index := 0
var _blade_trail_texture: Texture2D
var _blade_burst_texture: Texture2D
var _blast_fx_host: Node = null
var _blast_fx_host_add_pending := false


func try_update_or_activate(
	runtime: Object,
	delta: float,
	player_pos: Vector2,
	special_gauge: float,
	config: Dictionary,
	deps: Dictionary,
	input_snapshot: Dictionary,
	now_msec: int
) -> Dictionary:
	_update_presentation_effects(maxf(0.0, delta))
	_update_secondary_blast(maxf(0.0, delta), config, deps)
	if state != STATE_IDLE:
		return _update_active(runtime, delta, player_pos, special_gauge, config, deps, input_snapshot, now_msec)
	if not bool(input_snapshot.get("secondary_action_just_pressed", false)):
		return {}
	if not _can_enter(runtime, special_gauge, config, deps, now_msec):
		return {}
	_begin_entry(player_pos, config, deps)
	_play_entry_sound(deps)
	return _handled_result(special_gauge - ACTIVATION_COST, true)


func is_active() -> bool:
	return state != STATE_IDLE


func has_visible_effects() -> bool:
	return is_active() or blade_burst_active or blast_vfx_active or secondary_blast_pending or secondary_blast_vfx_active


func is_input_owned() -> bool:
	return state != STATE_IDLE


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if _asset_prewarm_step_index < PREWARM_PATHS.size():
		var path: String = str(PREWARM_PATHS[_asset_prewarm_step_index])
		var texture: Texture2D = ProjectResourceLoader.load_texture(path)
		if path == BLADE_TRAIL_TEXTURE_PATH:
			_blade_trail_texture = texture
		elif path == BLADE_BURST_TEXTURE_PATH:
			_blade_burst_texture = texture
		_asset_prewarm_step_index += 1
		return false
	if _asset_prewarm_step_index == PREWARM_PATHS.size():
		if not ImpactFlareTextureCache.prewarm_step():
			return false
		_asset_prewarm_step_index += 1
		return false
	if _asset_prewarm_step_index == PREWARM_PATHS.size() + 1:
		if not ViperWallLeapBlastFxHost.prewarm_assets_step():
			return false
		_asset_prewarm_step_index += 1
		return false
	if _asset_prewarm_step_index >= PREWARM_PATHS.size() + 2:
		_asset_prewarm_step_index = 0
		return true
	return false


func prewarm_runtime_nodes(owner: Object = null) -> void:
	ViperWallLeapBlastFxHost.prewarm_assets()
	if not (owner is Node):
		return
	var parent := owner as Node
	var host := _get_or_create_blast_fx_host_for_prewarm(parent)
	if host != null and host.has_method("prewarm_runtime_nodes"):
		host.prewarm_runtime_nodes()


func get_blast_vfx_pipeline_status() -> Dictionary:
	var status := ViperWallLeapBlastFxHost.build_pipeline_status()
	status["wall_leap_blast_core_seconds"] = BLAST_VFX_SECONDS
	status["wall_leap_blast_shards_tail_seconds"] = BLAST_SHARDS_TAIL_SECONDS
	status["wall_leap_fuse_body_heat_seconds"] = FUSE_SECONDS
	status["wall_leap_blast_body_core_seconds"] = BLAST_BODY_CORE_SECONDS
	status["wall_leap_blast_range_x"] = BLAST_RANGE_X
	status["wall_leap_secondary_blast_range_x"] = BLAST_SECONDARY_RANGE_X
	status["wall_leap_secondary_blast_delay_seconds"] = BLAST_SECONDARY_DELAY_SECONDS
	status["wall_leap_secondary_blast_vfx_seconds"] = BLAST_SECONDARY_VFX_SECONDS
	return status


func get_blast_vfx_host_status() -> Dictionary:
	if _is_valid_blast_fx_host() and _blast_fx_host.has_method("get_layer_status"):
		return _blast_fx_host.get_layer_status()
	return {}


func is_command_armable_from_owner(owner: Object, registry: Object) -> bool:
	if is_active():
		return true
	if owner == null or registry == null or not registry.has_method("get_cached_instance"):
		return false
	if str(owner.get("selected_character_type")).strip_edges().to_lower() != "viper":
		return false
	if owner.get("ball_active") != true or float(owner.get("special_gauge")) < ACTIVATION_COST:
		return false
	var skill_config: Object = _peek(registry, "viper_skill_config")
	if skill_config == null or not skill_config.has_method("is_skill_equipped") or not bool(skill_config.is_skill_equipped(SKILL_ID)):
		return false
	var skill_state: Object = _peek(registry, "viper_skill_state")
	if skill_state != null and skill_state.has_method("get_configured_cooldown_remaining"):
		if float(skill_state.get_configured_cooldown_remaining(SKILL_ID, Time.get_ticks_msec(), skill_config)) > 0.0:
			return false
	var dash_state: Object = _peek(registry, "smasher_dash_state")
	if _dash_busy(dash_state):
		return false
	var jetpack_state: Object = _peek(registry, "viper_jetpack_state")
	if jetpack_state != null and jetpack_state.has_method("is_airborne") and bool(jetpack_state.is_airborne(10.0)):
		return false
	var status_effect_state: Object = _peek(registry, "status_effect_state")
	if status_effect_state != null:
		if status_effect_state.has_method("is_player_stun_active") and bool(status_effect_state.is_player_stun_active()):
			return false
		if status_effect_state.has_method("has_status") and bool(status_effect_state.has_status("player", "stun")):
			return false
	var mythic_runtime: Object = _peek(registry, "mythic_item_runtime")
	for lock_method in ["is_horn_strawberry_skills_locked", "is_horn_strawberry_control_locked", "is_odins_eye_skills_locked", "is_odins_eye_control_locked"]:
		if mythic_runtime != null and mythic_runtime.has_method(lock_method) and bool(mythic_runtime.call(lock_method)):
			return false
	var viper_runtime: Object = _peek(registry, "viper_skill_runtime")
	if viper_runtime != null:
		if viper_runtime.has_method("_has_viper_attack_motion_active") and bool(viper_runtime._has_viper_attack_motion_active()):
			return false
		if str(viper_runtime.get("chaos_state")) == "startup":
			return false
	return not is_raid_ball_unavailable_from_owner(owner, registry)


func force_return(reason: String, deps: Dictionary = {}) -> bool:
	if state == STATE_IDLE or state == STATE_RETURN:
		return false
	forced_return_reason = reason
	_begin_return(deps)
	return true


func observe_ball_availability(context: Dictionary, deps: Dictionary) -> bool:
	if not is_active():
		return false
	if not _is_raid_ball_unavailable(context, deps):
		return false
	return force_return(str(context.get("ball_unavailable_reason", "ball_unavailable")), deps)


func observe_ball_availability_from_owner(owner: Object, registry: Object) -> bool:
	if not is_active() or not is_raid_ball_unavailable_from_owner(owner, registry):
		return false
	return force_return("live_ball_unavailable", {"audio": _peek(registry, "game_audio")})


func is_ball_unavailable(context: Dictionary, deps: Dictionary) -> bool:
	if not bool(context.get("ball_active", true)) or bool(context.get("waiting_for_serve", false)):
		return true
	if bool(context.get("skip_ball_motion_step", false)):
		return true
	if bool(context.get("stopwatch_freeze_active", false)) or bool(context.get("perk_resume_freeze_active", false)):
		return true
	if bool(context.get("viper_dmk_freeze_active", false)) or bool(context.get("viper_nerve_strike_freeze_active", false)):
		return true
	var viper_runtime: Object = deps.get("viper_skill_runtime", null)
	if viper_runtime != null:
		if viper_runtime.get("dmk_freeze_active") == true or viper_runtime.get("nerve_strike_freeze_active") == true:
			return true
	var power_state: Object = deps.get("ball_power_freeze_state", deps.get("power_state", null))
	if power_state != null and power_state.has_method("is_freeze_active") and bool(power_state.is_freeze_active()):
		return true
	var stage3_state: Object = deps.get("stage3_boss_skill_state", null)
	if _stage3_gameplay_hold_active(stage3_state):
		return true
	var stage7_state: Object = deps.get("stage7_akamu_state", null)
	if stage7_state != null and stage7_state.has_method("is_gameplay_freeze_active") and bool(stage7_state.is_gameplay_freeze_active()):
		return true
	return false


# 검기파도 이 판정을 빌려 쓴다. 오너의 공 소유 플래그는 검기파 자기 부착이 세우는 값이라
# 여기에는 싣지 않는다(실으면 부착 중 관측점마다 검기파가 스스로 초기화된다).
func is_ball_unavailable_from_owner(owner: Object, registry: Object) -> bool:
	if owner == null:
		return true
	return is_ball_unavailable(_build_owner_ball_context(owner, registry), _build_owner_ball_deps(registry))


# 월담야습 진입 게이트와 관측점이 함께 읽는 라이브 판정(설계 §2.2 "진입 게이트와 강제귀환이
# 같은 술어"). 플레이어 조작 config 에는 오너의 공 소유(skip_ball_motion_step)와 퍽 재개
# 정지가 실리지 않아, 진입은 통과하고 같은 프레임 공 경로 관측이 강제귀환하면서 기력 180과
# 쿨타임만 쓰고 제자리로 돌아오던 틈을 여기서 막는다.
func is_raid_ball_unavailable_from_owner(owner: Object, registry: Object) -> bool:
	if owner == null:
		return true
	var context := _build_owner_ball_context(owner, registry)
	context["skip_ball_motion_step"] = owner.get("skip_ball_motion_step") == true
	var perk_state: Object = _peek(registry, "runtime_perk_state")
	if perk_state != null and perk_state.has_method("get_ball_resume_context"):
		context.merge(perk_state.get_ball_resume_context(), true)
	return _is_raid_ball_unavailable(context, _build_owner_ball_deps(registry))


func _build_owner_ball_context(owner: Object, registry: Object) -> Dictionary:
	var context := {
		"ball_active": owner.get("ball_active") == true,
		"waiting_for_serve": _round_waiting(_peek(registry, "round_flow_state")),
		"viper_dmk_freeze_active": false,
		"viper_nerve_strike_freeze_active": false,
	}
	var viper_runtime: Object = _peek(registry, "viper_skill_runtime")
	if viper_runtime != null:
		context["viper_dmk_freeze_active"] = viper_runtime.get("dmk_freeze_active") == true
		context["viper_nerve_strike_freeze_active"] = viper_runtime.get("nerve_strike_freeze_active") == true
	var active_item_runtime: Object = _peek(registry, "active_item_runtime")
	if active_item_runtime != null and active_item_runtime.has_method("get_ball_collision_context"):
		context.merge(active_item_runtime.get_ball_collision_context(), true)
	var perk_state: Object = _peek(registry, "runtime_perk_state")
	if perk_state != null and perk_state.has_method("get_ball_collision_context"):
		context.merge(perk_state.get_ball_collision_context(), true)
	return context


func _build_owner_ball_deps(registry: Object) -> Dictionary:
	return {
		"registry": registry,
		"power_state": _peek(registry, "smasher_power_smash_state"),
		"stage3_boss_skill_state": _peek(registry, "stage3_boss_skill_state"),
		"stage7_akamu_state": _peek(registry, "stage7_akamu_state"),
	}


# HUD 구슬 범퍼 눌림(hud_bumper_dwell_state, 2026-09-15)은 6~8프레임 공을 소유(skip)하지만
# 반드시 반사 속도로 놓아 주는 튕김 연출이다. 설계 §2.2 가 막으려던 "공이 내려오지 않는 창"이
# 아니므로 월담야습의 강제귀환·진입 차단 사유에서 뺀다. 공이 HUD 구슬에 닿을 때마다 잠입이
# 진입 X 로 끌려 내려오던 회귀(사용자 2026-10-05)가 이 경로였다.
func _is_raid_ball_unavailable(context: Dictionary, deps: Dictionary) -> bool:
	if _is_serin_ball_owner_active(deps):
		return true
	if bool(context.get("skip_ball_motion_step", false)) and _is_hud_bumper_dwell_owning_ball(deps):
		var availability := context.duplicate()
		availability["skip_ball_motion_step"] = false
		return is_ball_unavailable(availability, deps)
	return is_ball_unavailable(context, deps)


# 세린 자신의 공 소유(혼천흑창 흑점 형성·소유·해제 대기, 검기파 부착·해제 대기)는 공유 skip 플래그보다
# 먼저 본다(검기파 판정과 같은 기준). 흑점은 효과 갱신에서 형성되고 다음 공 업데이트에서야 공을 끌어오므로
# 형성 직후 플레이어 조작 틱에는 skip 이 아직 false 다. 범퍼 눌림과 겹치면 skip 은 마지막에 쓴 범퍼 값만
# 남고 공 위치도 범퍼가 덮는다. 두 경우 모두 플래그로는 흑점을 볼 수 없다(리뷰 2026-10-05).
func _is_serin_ball_owner_active(deps: Dictionary) -> bool:
	var viper_runtime: Object = _resolve_dep(deps, "viper_skill_runtime")
	if viper_runtime == null:
		return false
	if str(viper_runtime.get("chaos_state")) == "blackhole" or viper_runtime.get("chaos_ball_motion_owned") == true or viper_runtime.get("chaos_release_pending") == true:
		return true
	var ricochet_value: Variant = viper_runtime.get("ricochet_slash_state")
	if typeof(ricochet_value) != TYPE_OBJECT or not is_instance_valid(ricochet_value):
		return false
	var ricochet: Object = ricochet_value
	return (
		(ricochet.has_method("has_carried_ball") and bool(ricochet.has_carried_ball()))
		or ricochet.get("_carry_release_pending") == true
	)


func _is_hud_bumper_dwell_owning_ball(deps: Dictionary) -> bool:
	var dwell: Object = _resolve_dep(deps, "hud_bumper_dwell_state")
	return dwell != null and dwell.has_method("is_active") and bool(dwell.is_active())


func _resolve_dep(deps: Dictionary, key: String) -> Object:
	var value: Variant = deps.get(key, null)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return _peek(deps.get("registry", null), key)


func get_actor_draw_context() -> Dictionary:
	if not is_active():
		return {}
	var body_heat_ratio := _get_body_heat_ratio()
	var context := {
		"player_pos": current_pos,
		"player_speed": float(lateral_motion_dir),
		"player_sprite_modulate": _get_actor_sprite_modulate(body_heat_ratio),
		"player_walk_direction": facing_dir,
		"player_sprite_frame": walk_frame if lateral_motion_dir != 0 else 0,
		"viper_wall_leap_raid_visual_y_offset": maxf(0.0, INFILTRATION_VISUAL_MIN_Y - current_pos.y),
		"viper_wall_leap_raid_active": true,
		"viper_wall_leap_raid_state": state,
		"viper_wall_leap_raid_body_heat_active": state == STATE_FUSE,
		"viper_wall_leap_raid_body_heat_ratio": body_heat_ratio,
	}
	if _is_slash_animation_visible():
		context.merge({
			"player_hit_active": true,
			"player_hit_center": false,
			"player_hit_side": facing_dir,
			"player_hit_frame": _get_slash_animation_frame(),
			"player_hit_frame_count": SLASH_FRAME_COUNT,
			"player_hit_timer": maxf(0.0, SLASH_ANIMATION_SECONDS - slash_animation_elapsed_seconds),
			"player_hit_anim_duration": SLASH_ANIMATION_SECONDS,
			"player_hit_effective_anim_duration": SLASH_ANIMATION_SECONDS,
			"player_hit_lunge_x": 0.0,
			"player_hit_lunge_y": 0.0,
			"player_hit_scale_x": 0.0,
			"player_hit_scale_y": 0.0,
			# 좌클릭 검기는 발차기(기본 타격 시트)가 아니라 칼 휘두르기다.
			"player_hit_variant": "viper_slash",
		}, true)
	return context


func get_ball_collision_context() -> Dictionary:
	if not is_active():
		return {"player_guard_available": true, "ball_motion_step_multiplier": 1.0}
	return {
		"player_guard_available": false,
		"ball_motion_step_multiplier": BALL_MOTION_MULTIPLIER if _uses_infiltration_ball_slow() else 1.0,
		"viper_wall_leap_raid_active": true,
		"viper_wall_leap_raid_state": state,
	}


func get_boss_ai_context() -> Dictionary:
	var result := get_ball_collision_context()
	result.erase("player_guard_available")
	return result


func get_snapshot() -> Dictionary:
	return {
		"wall_leap_raid_state": state,
		"wall_leap_raid_active": is_active(),
		"wall_leap_raid_input_owned": is_input_owned(),
		"wall_leap_raid_player_guard_available": not is_active(),
		"wall_leap_raid_ball_motion_step_multiplier": BALL_MOTION_MULTIPLIER if _uses_infiltration_ball_slow() else 1.0,
		"wall_leap_raid_entry_pos": entry_pos,
		"wall_leap_raid_current_pos": current_pos,
		"wall_leap_raid_return_target_pos": tween_target_pos if state == STATE_RETURN else entry_pos,
		"wall_leap_raid_facing_dir": facing_dir,
		"wall_leap_raid_lateral_motion_dir": lateral_motion_dir,
		"wall_leap_raid_slash_frame": _get_slash_animation_frame(),
		"wall_leap_raid_slash_elapsed_seconds": slash_animation_elapsed_seconds,
		"wall_leap_raid_slash_presentation_active": slash_presentation_active,
		"wall_leap_raid_blade_active": blade_active,
		"wall_leap_raid_blade_pos": blade_pos,
		"wall_leap_raid_blade_previous_pos": blade_previous_pos,
		"wall_leap_raid_blade_origin_player_center_x": blade_origin_player_center_x,
		"wall_leap_raid_blade_direction": blade_direction,
		"wall_leap_raid_blade_burst_active": blade_burst_active,
		"wall_leap_raid_blade_burst_pos": blade_burst_pos,
		"wall_leap_raid_fuse_visual_center": fuse_visual_center,
		"wall_leap_raid_blast_vfx_active": blast_vfx_active,
		"wall_leap_raid_blast_vfx_elapsed_seconds": blast_vfx_elapsed_seconds,
		"wall_leap_raid_blast_vfx_origin": blast_vfx_origin,
		"wall_leap_raid_blast_vfx_hit": blast_vfx_hit,
		"wall_leap_raid_blast_vfx_hit_pos": blast_vfx_hit_pos,
		"wall_leap_raid_secondary_blast_pending": secondary_blast_pending,
		"wall_leap_raid_secondary_blast_vfx_active": secondary_blast_vfx_active,
		"wall_leap_raid_secondary_blast_vfx_elapsed_seconds": secondary_blast_vfx_elapsed_seconds,
		"wall_leap_raid_secondary_blast_vfx_origin": secondary_blast_vfx_origin,
		"wall_leap_raid_secondary_blast_vfx_hit": secondary_blast_vfx_hit,
		"wall_leap_raid_secondary_blast_vfx_hit_pos": secondary_blast_vfx_hit_pos,
		"wall_leap_raid_elapsed_seconds": elapsed_seconds,
		"wall_leap_raid_forced_return_reason": forced_return_reason,
		"wall_leap_raid_last_action": last_action,
		"wall_leap_raid_last_action_hit": last_action_hit,
		"wall_leap_raid_last_committed_cost": last_committed_cost,
	}


func reset() -> void:
	state = STATE_IDLE
	elapsed_seconds = 0.0
	entry_pos = Vector2.ZERO
	current_pos = Vector2.ZERO
	tween_start_pos = Vector2.ZERO
	tween_target_pos = Vector2.ZERO
	facing_dir = 1
	lateral_motion_dir = 0
	walk_odometer_px = 0.0
	walk_frame = 0
	slash_animation_elapsed_seconds = 0.0
	slash_presentation_active = false
	blade_active = false
	blade_pos = Vector2.ZERO
	blade_previous_pos = Vector2.ZERO
	blade_origin_player_center_x = 0.0
	blade_direction = 1
	blade_burst_active = false
	blade_burst_elapsed_seconds = 0.0
	blade_burst_pos = Vector2.ZERO
	blade_burst_direction = 1
	fuse_visual_center = Vector2.ZERO
	_clear_blast_vfx()
	forced_return_reason = ""
	last_action = ""
	last_action_hit = false
	last_committed_cost = 0.0
	_landing_cooldown_pending = false
	_return_sound_pending = false
	# 라운드 리셋은 deps 가 없으므로 소리는 gameplay_loop_audio_cleanup 의 stop_viper_wall_leap_fuse 가 멈춘다.
	_fuse_sound_active = false


func _can_enter(runtime: Object, special_gauge: float, config: Dictionary, deps: Dictionary, now_msec: int) -> bool:
	if str(config.get("selected_character_type", "viper")).strip_edges().to_lower() != "viper":
		return false
	if special_gauge < ACTIVATION_COST or not bool(config.get("ball_active", true)):
		return false
	if runtime.visibility_query.is_control_locked(deps) or runtime.visibility_query.is_round_waiting_for_serve(deps):
		return false
	if runtime.visibility_query.is_dash_motion_busy(deps) or runtime.visibility_query.is_viper_airborne(deps):
		return false
	if runtime._has_viper_attack_motion_active() or runtime.chaos_state == "startup":
		return false
	var skill_config: Object = runtime.visibility_query.get_viper_skill_config(deps)
	# 실전 deps 에는 액터 드라이버가 배틀 오너를 싣는다. 관측점과 같은 라이브 출처로 막아야
	# 공 소유·정지 중 진입이 기력·쿨타임만 쓰고 즉시 귀환하지 않는다(설계 §2.2 (a)).
	var owner: Object = deps.get("owner", null)
	return (
		runtime.visibility_query.is_skill_equipped(skill_config, SKILL_ID)
		and runtime.visibility_query.is_configured_skill_ready(SKILL_ID, deps, now_msec)
		and not _is_raid_ball_unavailable(config, deps)
		and not (owner != null and is_raid_ball_unavailable_from_owner(owner, deps.get("registry", null)))
	)


func _begin_entry(player_pos: Vector2, config: Dictionary, deps: Dictionary) -> void:
	state = STATE_INFILTRATE_IN
	elapsed_seconds = 0.0
	entry_pos = player_pos
	current_pos = player_pos
	tween_start_pos = player_pos
	var boss_pos: Vector2 = _vector2(config.get("boss_pos", Vector2(380.0, 40.0)), Vector2(380.0, 40.0))
	tween_target_pos = Vector2(player_pos.x, boss_pos.y)
	var player_width := maxf(1.0, float(config.get("paddle_width", config.get("player_paddle_width", 155.0))))
	var boss_width := maxf(1.0, float(config.get("boss_paddle_width", 100.0)))
	facing_dir = 1 if boss_pos.x + boss_width * 0.5 >= player_pos.x + player_width * 0.5 else -1
	lateral_motion_dir = 0
	_clear_blade_action_state()
	_clear_blade_burst()
	_clear_blast_vfx()
	fuse_visual_center = Vector2.ZERO
	forced_return_reason = ""
	last_action = "entry"
	last_action_hit = false
	last_committed_cost = ACTIVATION_COST
	_landing_cooldown_pending = false
	_suppress_primary_pointer_until_release(deps)


func _update_active(runtime: Object, delta: float, player_pos: Vector2, special_gauge: float, config: Dictionary, deps: Dictionary, input_snapshot: Dictionary, now_msec: int) -> Dictionary:
	var safe_delta := maxf(0.0, delta)
	if _return_sound_pending and _play_return_sound(deps):
		_return_sound_pending = false
	if state != STATE_RETURN and _is_raid_ball_unavailable(config, deps):
		force_return("player_update_ball_unavailable", deps)
	match state:
		STATE_INFILTRATE_IN:
			lateral_motion_dir = 0
			elapsed_seconds += safe_delta
			current_pos = _arc_position(tween_start_pos, tween_target_pos, elapsed_seconds / TWEEN_SECONDS)
			if elapsed_seconds >= TWEEN_SECONDS:
				state = STATE_INFILTRATING
				elapsed_seconds = 0.0
				current_pos = tween_target_pos
		STATE_INFILTRATING:
			elapsed_seconds += safe_delta
			_update_lateral_position(safe_delta, config, input_snapshot)
			if bool(input_snapshot.get("mouse_left_just_pressed", false)):
				state = STATE_SLASH
				elapsed_seconds = 0.0
				slash_animation_elapsed_seconds = 0.0
				slash_presentation_active = true
				lateral_motion_dir = 0
				blade_direction = facing_dir
				last_action = "slash"
				last_action_hit = false
				last_committed_cost = 0.0
				return _handled_result(special_gauge, false)
			if bool(input_snapshot.get("secondary_action_just_pressed", false)) and elapsed_seconds >= RMB_INPUT_LOCK_SECONDS:
				state = STATE_FUSE
				elapsed_seconds = 0.0
				fuse_visual_center = _presentation_body_center(config)
				last_action = "fuse"
				last_action_hit = false
				last_committed_cost = 0.0
				_play_fuse_sound(deps)
				return _handled_result(special_gauge, false)
		STATE_FUSE:
			elapsed_seconds += safe_delta
			_update_lateral_position(safe_delta, config, input_snapshot)
			fuse_visual_center = _presentation_body_center(config)
			if elapsed_seconds >= FUSE_SECONDS:
				last_action = "blast"
				last_action_hit = _commit_blast(config, deps)
				# 큐는 폭발 순간에 끝나도록 만든 길이라 여기서는 멈추지 않는다.
				_fuse_sound_active = false
				_play_blast_sound(deps)
				_begin_return(deps, false, config)
		STATE_SLASH:
			lateral_motion_dir = 0
			elapsed_seconds += safe_delta
			slash_animation_elapsed_seconds += safe_delta
			if slash_animation_elapsed_seconds >= SLASH_FRAME_SECONDS * float(SLASH_IMPACT_FRAME):
				_spawn_blade(config, deps)
		STATE_BLADE_FLIGHT:
			lateral_motion_dir = 0
			elapsed_seconds += safe_delta
			slash_animation_elapsed_seconds = minf(SLASH_ANIMATION_SECONDS, slash_animation_elapsed_seconds + safe_delta)
			_update_blade_flight(safe_delta, config, deps)
		STATE_RETURN:
			lateral_motion_dir = 0
			if slash_presentation_active:
				slash_animation_elapsed_seconds = minf(SLASH_ANIMATION_SECONDS, slash_animation_elapsed_seconds + safe_delta)
				if slash_animation_elapsed_seconds >= SLASH_ANIMATION_SECONDS:
					slash_presentation_active = false
			_suppress_primary_pointer_until_release(deps)
			elapsed_seconds += safe_delta
			current_pos = _arc_position(tween_start_pos, tween_target_pos, elapsed_seconds / TWEEN_SECONDS)
			if elapsed_seconds >= TWEEN_SECONDS:
				current_pos = tween_target_pos
				if _landing_cooldown_pending:
					runtime._trigger_configured_skill_cooldown(SKILL_ID, runtime.visibility_query.get_viper_skill_config(deps), deps, now_msec)
					runtime._trigger_orb_gauge_spin(deps, now_msec)
				_landing_cooldown_pending = false
				state = STATE_IDLE
				elapsed_seconds = 0.0
				return _handled_result(special_gauge, false, RETURN_COLLISION_COOLDOWN)
	return _handled_result(special_gauge, false)


func _begin_return(deps: Dictionary = {}, preserve_slash_animation: bool = false, ball_return_config: Dictionary = {}) -> void:
	if state == STATE_RETURN:
		return
	_stop_cancelled_fuse_sound(deps)
	_clear_blade_action_state(not preserve_slash_animation)
	fuse_visual_center = Vector2.ZERO
	state = STATE_RETURN
	elapsed_seconds = 0.0
	lateral_motion_dir = 0
	tween_start_pos = current_pos
	tween_target_pos = _ball_arrival_return_pos(ball_return_config) if not ball_return_config.is_empty() else entry_pos
	_landing_cooldown_pending = true
	_return_sound_pending = not _play_return_sound(deps)


func _update_lateral_position(delta: float, config: Dictionary, input_snapshot: Dictionary) -> void:
	var direction := clampf(float(input_snapshot.get("direction", 0.0)), -1.0, 1.0)
	if absf(direction) <= 0.01:
		lateral_motion_dir = 0
		walk_odometer_px = 0.0
		walk_frame = 0
		return
	facing_dir = 1 if direction > 0.0 else -1
	lateral_motion_dir = facing_dir
	var speed := maxf(0.0, float(config.get("paddle_speed", 4.0))) * 60.0
	var width := maxf(1.0, float(config.get("width", 760.0)))
	var paddle_width := maxf(1.0, float(config.get("paddle_width", config.get("player_paddle_width", 155.0))))
	var previous_x := current_pos.x
	current_pos.x = clampf(current_pos.x + direction * speed * delta, 0.0, maxf(0.0, width - paddle_width))
	# 공용 걷기 오도미터와 같은 예산(최고 속도 x 60fps x 0.10s)으로 한 프레임씩 굴린다.
	# 벽에 막혀 실제 이동이 0 이면 프레임도 멈춘다(제자리 걸음 금지).
	var distance_budget := maxf(1.0, maxf(0.0, float(config.get("paddle_speed", 4.0))) * 60.0 * WALK_FRAME_SECONDS)
	walk_odometer_px += absf(current_pos.x - previous_x)
	if walk_odometer_px >= distance_budget:
		walk_odometer_px -= distance_budget
		walk_frame = (walk_frame + 1) % WALK_FRAME_COUNT


func _spawn_blade(config: Dictionary, deps: Dictionary) -> void:
	if state != STATE_SLASH:
		return
	var centers := _combat_centers(config)
	var player_center: Vector2 = centers.get("player", current_pos)
	blade_origin_player_center_x = player_center.x
	blade_direction = facing_dir
	blade_previous_pos = player_center
	blade_pos = Vector2(
		player_center.x + float(blade_direction) * BLADE_SPAWN_FORWARD_OFFSET,
		player_center.y + BLADE_SPAWN_VERTICAL_OFFSET
	)
	blade_active = true
	state = STATE_BLADE_FLIGHT
	elapsed_seconds = 0.0
	_start_blade_burst(blade_pos, blade_direction)
	_play_slash_sound(deps)
	if _blade_segment_hits_boss(player_center.x, blade_pos.x, config):
		_commit_blade_hit(config, deps)


func _update_blade_flight(delta: float, config: Dictionary, deps: Dictionary) -> void:
	if state != STATE_BLADE_FLIGHT or not blade_active:
		return
	var width := maxf(1.0, float(config.get("width", 760.0)))
	var range_limit_x := blade_origin_player_center_x + float(blade_direction) * BLADE_MAX_RANGE_X
	var wall_limit_x := width if blade_direction > 0 else 0.0
	var intended_x := blade_pos.x + float(blade_direction) * BLADE_SPEED_PER_FRAME * delta * 60.0
	var next_x: float
	if blade_direction > 0:
		next_x = minf(intended_x, minf(range_limit_x, wall_limit_x))
	else:
		next_x = maxf(intended_x, maxf(range_limit_x, wall_limit_x))
	blade_previous_pos = blade_pos
	blade_pos.x = next_x
	if _blade_segment_hits_boss(blade_previous_pos.x, blade_pos.x, config):
		_commit_blade_hit(config, deps)
		return
	if is_equal_approx(blade_pos.x, range_limit_x) or is_equal_approx(blade_pos.x, wall_limit_x):
		_finish_blade_flight(false, config, deps)


func _blade_segment_hits_boss(from_x: float, to_x: float, config: Dictionary) -> bool:
	var centers := _combat_centers(config)
	var boss_center: Vector2 = centers.get("boss", Vector2.ZERO)
	var offset_from_origin := boss_center.x - blade_origin_player_center_x
	if signf(offset_from_origin) != float(blade_direction) or absf(offset_from_origin) > BLADE_MAX_RANGE_X:
		return false
	var segment_min := minf(from_x, to_x)
	var segment_max := maxf(from_x, to_x)
	return boss_center.x >= segment_min and boss_center.x <= segment_max


func _commit_blade_hit(config: Dictionary, deps: Dictionary) -> void:
	if not blade_active:
		return
	var centers := _combat_centers(config)
	var boss_center: Vector2 = centers.get("boss", blade_pos)
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null and status_effect_state.has_method("apply_status"):
		status_effect_state.apply_status("boss", "slow", SLOW_FRAMES, {"multiplier": SLOW_MULTIPLIER, "cleansable": true}, SKILL_ID)
	last_action_hit = true
	blade_pos.x = boss_center.x
	_finish_blade_flight(true, config, deps)


func _finish_blade_flight(hit: bool, config: Dictionary, deps: Dictionary) -> void:
	if not blade_active:
		return
	var impact_pos := blade_pos
	var impact_direction := blade_direction
	blade_active = false
	_begin_return(deps, true, config)
	_start_blade_burst(impact_pos, impact_direction)
	if not hit:
		last_action_hit = false


func draw_effects(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO, node_fx_layout: Dictionary = {}) -> void:
	if canvas == null:
		return
	_draw_body_heat_telegraph(canvas, shake_offset)
	if not _sync_blast_fx_host(canvas, shake_offset, node_fx_layout):
		_draw_blast_vfx_fallback(canvas, shake_offset)
	_draw_secondary_blast_vfx(canvas, shake_offset)
	if blade_active and _blade_trail_texture != null:
		var tip := blade_pos + shake_offset
		var trail_rect := _blade_tip_rect(tip, blade_direction, BLADE_TRAIL_DRAW_SIZE)
		var glow_rect := trail_rect.grow(5.0)
		_draw_directional_texture_region(
			canvas,
			_blade_trail_texture,
			BLADE_TRAIL_SOURCE_RECT,
			glow_rect,
			blade_direction,
			Color(0.35, 0.72, 1.0, 0.28)
		)
		_draw_directional_texture_region(
			canvas,
			_blade_trail_texture,
			BLADE_TRAIL_SOURCE_RECT,
			trail_rect,
			blade_direction,
			Color(0.82, 0.95, 1.0, 0.96)
		)
	if blade_burst_active and _blade_burst_texture != null:
		var ratio := clampf(blade_burst_elapsed_seconds / BLADE_BURST_SECONDS, 0.0, 1.0)
		var scale := lerpf(0.72, 1.12, ratio)
		var burst_size := BLADE_BURST_DRAW_SIZE * scale
		var burst_rect := Rect2(blade_burst_pos + shake_offset - burst_size * 0.5, burst_size)
		_draw_directional_texture_region(
			canvas,
			_blade_burst_texture,
			BLADE_BURST_SOURCE_RECT,
			burst_rect,
			blade_burst_direction,
			Color(0.72, 0.91, 1.0, (1.0 - ratio) * 0.92)
		)


func _update_blade_burst(delta: float) -> void:
	if not blade_burst_active:
		return
	blade_burst_elapsed_seconds += delta
	if blade_burst_elapsed_seconds >= BLADE_BURST_SECONDS:
		_clear_blade_burst()


func _update_presentation_effects(delta: float) -> void:
	_update_blade_burst(delta)
	if not blast_vfx_active:
		return
	blast_vfx_elapsed_seconds += delta
	if blast_vfx_elapsed_seconds >= BLAST_SHARDS_TAIL_SECONDS:
		_clear_primary_blast_vfx()


func _update_secondary_blast(delta: float, config: Dictionary, deps: Dictionary) -> void:
	if secondary_blast_vfx_active:
		secondary_blast_vfx_elapsed_seconds += delta
		if secondary_blast_vfx_elapsed_seconds >= BLAST_SECONDARY_VFX_SECONDS:
			_clear_secondary_blast_vfx()
	if not secondary_blast_pending:
		return
	secondary_blast_delay_elapsed_seconds += delta
	if secondary_blast_delay_elapsed_seconds < BLAST_SECONDARY_DELAY_SECONDS:
		return
	secondary_blast_pending = false
	_commit_secondary_blast(config, deps)


func _draw_body_heat_telegraph(canvas: CanvasItem, shake_offset: Vector2) -> void:
	if state != STATE_FUSE or fuse_visual_center == Vector2.ZERO:
		return
	var ratio := clampf(elapsed_seconds / FUSE_SECONDS, 0.0, 1.0)
	var heat_ratio := _smoothstep(ratio)
	var center := fuse_visual_center + shake_offset
	var pulse := 0.5 + 0.5 * sin(ratio * TAU * 6.0)
	var aura_diameter := lerpf(FUSE_BODY_AURA_MIN_DIAMETER, FUSE_BODY_AURA_MAX_DIAMETER, heat_ratio)
	ImpactFlareTextureCache.draw_glow(canvas, center, aura_diameter * (1.04 + pulse * 0.08), Color(0.88, 0.015, 0.008), 0.18 + heat_ratio * 0.42)
	ImpactFlareTextureCache.draw_glow(canvas, center, aura_diameter * 0.58, Color(1.0, 0.12, 0.018), 0.22 + heat_ratio * 0.52)
	if ratio >= FUSE_BODY_WHITE_HOT_START_RATIO:
		var white_hot_ratio := clampf((ratio - FUSE_BODY_WHITE_HOT_START_RATIO) / (1.0 - FUSE_BODY_WHITE_HOT_START_RATIO), 0.0, 1.0)
		ImpactFlareTextureCache.draw_glow(canvas, center, lerpf(28.0, 64.0, white_hot_ratio), Color(1.0, 0.68, 0.22), 0.34 + white_hot_ratio * 0.50)
		ImpactFlareTextureCache.draw_sparkle(canvas, center, lerpf(9.0, 21.0, white_hot_ratio), Color(1.0, 0.96, 0.76), 0.45 + white_hot_ratio * 0.48)
	var spark_count := int(floor(heat_ratio * 6.0))
	for index in range(spark_count):
		var angle := -1.91 + float(index) * 1.17 + ratio * 0.38
		var distance := lerpf(31.0, 53.0, heat_ratio) + float(index % 2) * 8.0
		var spark_pos := center + Vector2.from_angle(angle) * distance
		var spark_color := Color(1.0, 0.20, 0.035) if index < 4 else Color(0.83, 0.15, 0.58)
		ImpactFlareTextureCache.draw_sparkle(canvas, spark_pos, 4.0 + heat_ratio * 3.0, spark_color, 0.30 + heat_ratio * 0.52)


func get_fuse_visual_snapshot() -> Dictionary:
	var ratio := clampf(elapsed_seconds / FUSE_SECONDS, 0.0, 1.0) if state == STATE_FUSE else 0.0
	var heat_ratio := _smoothstep(ratio)
	return {
		"heat_progress": ratio,
		"body_heat_ratio": heat_ratio,
		"body_center": fuse_visual_center,
		"body_modulate": _get_actor_sprite_modulate(heat_ratio),
		"aura_diameter": lerpf(FUSE_BODY_AURA_MIN_DIAMETER, FUSE_BODY_AURA_MAX_DIAMETER, heat_ratio),
	}


func _sync_blast_fx_host(canvas: CanvasItem, shake_offset: Vector2, node_fx_layout: Dictionary) -> bool:
	if not blast_vfx_active:
		_hide_blast_fx_host()
		return true
	var host := _get_or_create_blast_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return false
	var render_scale := maxf(0.01, float(node_fx_layout.get("render_scale", 1.0)))
	var game_offset: Vector2 = node_fx_layout.get("game_offset", Vector2.ZERO)
	var origin_screen := game_offset + (blast_vfx_origin + shake_offset) * render_scale
	var hit_screen := game_offset + (blast_vfx_hit_pos + shake_offset) * render_scale
	host.sync_state({
		"active": true,
		"phase": "blast",
		"progress": clampf(blast_vfx_elapsed_seconds / BLAST_VFX_SECONDS, 0.0, 1.0),
		"body_core_progress": clampf(blast_vfx_elapsed_seconds / BLAST_BODY_CORE_SECONDS, 0.0, 1.0),
		"shards_tail_progress": clampf(blast_vfx_elapsed_seconds / BLAST_SHARDS_TAIL_SECONDS, 0.0, 1.0),
		"origin_screen": origin_screen,
		"hit_screen": hit_screen,
		"playfield_origin_screen": game_offset,
		"playfield_size_screen": node_fx_layout.get("game_size", Vector2(760.0, 750.0) * render_scale),
		"hit": blast_vfx_hit,
		"render_scale": render_scale,
		# 경화수월 반전(직접 부착 호스트): 축 = 전장 중심 + 셰이크(스크린 px).
		"mirrored": bool(node_fx_layout.get("mirrored", false)),
		"mirror_axis_x": float(node_fx_layout.get("mirror_axis_x", 0.0)) + shake_offset.x * render_scale,
	}, true)
	return host.is_inside_tree()


func _get_body_heat_ratio() -> float:
	if state != STATE_FUSE:
		return 0.0
	return _smoothstep(clampf(elapsed_seconds / FUSE_SECONDS, 0.0, 1.0))


func _get_actor_sprite_modulate(body_heat_ratio: float) -> Color:
	if state == STATE_FUSE:
		var red_ratio := clampf(body_heat_ratio / FUSE_BODY_WHITE_HOT_START_RATIO, 0.0, 1.0)
		var result := INFILTRATION_SPRITE_MODULATE.lerp(FUSE_BODY_RED_MODULATE, red_ratio)
		if body_heat_ratio > FUSE_BODY_WHITE_HOT_START_RATIO:
			var white_hot_ratio := clampf((body_heat_ratio - FUSE_BODY_WHITE_HOT_START_RATIO) / (1.0 - FUSE_BODY_WHITE_HOT_START_RATIO), 0.0, 1.0)
			result = result.lerp(FUSE_BODY_WHITE_HOT_MODULATE, white_hot_ratio)
		var pulse := 0.5 + 0.5 * sin(clampf(elapsed_seconds / FUSE_SECONDS, 0.0, 1.0) * TAU * 6.0)
		result.r += body_heat_ratio * pulse * 0.18
		return result
	if state == STATE_RETURN and last_action == "blast" and blast_vfx_active:
		if blast_vfx_elapsed_seconds <= BLAST_BODY_VANISH_SECONDS:
			return Color(2.05, 0.28, 0.08, 0.035)
		if blast_vfx_elapsed_seconds < BLAST_BODY_REMATERIALIZE_SECONDS:
			var rematerialize_ratio := (blast_vfx_elapsed_seconds - BLAST_BODY_VANISH_SECONDS) / (BLAST_BODY_REMATERIALIZE_SECONDS - BLAST_BODY_VANISH_SECONDS)
			return Color(1.62, 0.18, 0.07, 0.08).lerp(INFILTRATION_SPRITE_MODULATE, _smoothstep(rematerialize_ratio))
	return INFILTRATION_SPRITE_MODULATE


func _smoothstep(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)


func _get_or_create_blast_fx_host(canvas: CanvasItem) -> Node:
	if _is_valid_blast_fx_host():
		return _blast_fx_host
	_blast_fx_host = null
	_blast_fx_host_add_pending = false
	if not (canvas is Node):
		return null
	var parent := canvas as Node
	var existing := parent.get_node_or_null("ViperWallLeapBlastFxHost")
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_blast_fx_host = existing
		_blast_fx_host_add_pending = false
		return _blast_fx_host
	_blast_fx_host = ViperWallLeapBlastFxHost.new()
	_blast_fx_host.name = "ViperWallLeapBlastFxHost"
	_blast_fx_host.visible = false
	if not _blast_fx_host_add_pending:
		_blast_fx_host_add_pending = true
		parent.call_deferred("add_child", _blast_fx_host)
	return _blast_fx_host


func _get_or_create_blast_fx_host_for_prewarm(parent: Node) -> Node:
	if _is_valid_blast_fx_host():
		return _blast_fx_host
	_blast_fx_host = null
	_blast_fx_host_add_pending = false
	var existing := parent.get_node_or_null("ViperWallLeapBlastFxHost")
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_blast_fx_host = existing
		_blast_fx_host_add_pending = false
		return _blast_fx_host
	_blast_fx_host = ViperWallLeapBlastFxHost.new()
	_blast_fx_host.name = "ViperWallLeapBlastFxHost"
	_blast_fx_host.visible = false
	parent.add_child(_blast_fx_host)
	_blast_fx_host_add_pending = false
	return _blast_fx_host


func _hide_blast_fx_host() -> void:
	if _is_valid_blast_fx_host() and _blast_fx_host.has_method("set_active"):
		_blast_fx_host.set_active(false)


func _is_valid_blast_fx_host() -> bool:
	return _blast_fx_host != null and is_instance_valid(_blast_fx_host) and not _blast_fx_host.is_queued_for_deletion()


func _draw_blast_vfx_fallback(canvas: CanvasItem, shake_offset: Vector2) -> void:
	if not blast_vfx_active:
		return
	var ratio := clampf(blast_vfx_elapsed_seconds / BLAST_VFX_SECONDS, 0.0, 1.0)
	var fade := pow(1.0 - ratio, 0.92)
	var center := blast_vfx_origin + shake_offset
	ImpactFlareTextureCache.draw_glow(canvas, center, lerpf(58.0, 132.0, ratio), Color(1.0, 0.32, 0.06), fade * 0.72)
	ImpactFlareTextureCache.draw_burst(canvas, center, lerpf(46.0, 118.0, ratio), Color(1.0, 0.84, 0.34), fade * 0.82)


# 2차 폭발(추가 폭발): 1차 폭발 원점의 양옆 ±BLAST_SECONDARY_RANGE_X 지점에서 각각 따로
# 불기둥이 솟구치고 불티가 튀어오른다. 두 분출은 서로 이어지지 않는다(가운데 띠 없음).
# 절차 드로우만 사용하며(발광 텍스처 캐시), 불티 흩어짐은 결정적 해시라 게임플레이 RNG 를 건드리지 않는다.
# 겹 구성(한쪽): 바닥 점화 2겹 / 불기둥 세로 발광 4겹(심홍→주황→금→백열) / 점화 폭발 광선+발광+섬광 / 불티 11개.
func _draw_secondary_blast_vfx(canvas: CanvasItem, shake_offset: Vector2) -> void:
	if not secondary_blast_vfx_active:
		return
	var glow_texture: Texture2D = ImpactFlareTextureCache.get_glow_texture()
	var elapsed := secondary_blast_vfx_elapsed_seconds
	var ratio := clampf(elapsed / BLAST_SECONDARY_VFX_SECONDS, 0.0, 1.0)
	var rise := 1.0 - pow(1.0 - ratio, 2.2)
	var flash := pow(maxf(0.0, 1.0 - ratio / 0.22), 1.3)
	var fade := pow(1.0 - ratio, 0.9)
	var center := secondary_blast_vfx_origin + shake_offset + Vector2(0.0, BLAST_SECONDARY_Y_OFFSET)
	for side_index in range(2):
		var side := -1.0 if side_index == 0 else 1.0
		var base := center + Vector2(side * BLAST_SECONDARY_RANGE_X, 0.0)
		var flicker := 1.0 + 0.08 * sin(elapsed * 41.0 + side * 1.7)
		# 바닥 점화 발광: 좁게 두어 반대쪽과 이어지지 않는다.
		ImpactFlareTextureCache.draw_glow(canvas, base, lerpf(18.0, 34.0, rise), Color(0.90, 0.14, 0.03), fade * 0.55)
		ImpactFlareTextureCache.draw_glow(canvas, base, lerpf(12.0, 22.0, rise), Color(1.0, 0.44, 0.09), fade * 0.80)
		# 불기둥: 세로로 늘어난 발광이 위로 자란다. 가운데 기둥 + 좌우로 갈라지는 불혀 2개.
		var plume_h := lerpf(52.0, 150.0, rise) * flicker
		var plume_w := lerpf(46.0, 82.0, rise) * (2.0 - flicker)
		var plume_center := base + Vector2(side * 4.0 * rise, -plume_h * 0.5 + 8.0)
		_draw_stretched_glow(canvas, glow_texture, plume_center, Vector2(plume_w * 1.8, plume_h * 1.25), Color(0.86, 0.10, 0.02), fade * 0.50)
		_draw_stretched_glow(canvas, glow_texture, plume_center, Vector2(plume_w * 1.25, plume_h), Color(1.0, 0.38, 0.06), fade * 0.84)
		_draw_stretched_glow(canvas, glow_texture, plume_center + Vector2(0.0, plume_h * 0.12), Vector2(plume_w * 0.72, plume_h * 0.78), Color(1.0, 0.78, 0.30), fade * 0.95)
		_draw_stretched_glow(canvas, glow_texture, plume_center + Vector2(0.0, plume_h * 0.22), Vector2(plume_w * 0.38, plume_h * 0.50), Color(1.0, 0.97, 0.84), minf(1.0, flash * 0.9 + fade * 0.42))
		for tongue_index in range(2):
			var tongue_side := -1.0 if tongue_index == 0 else 1.0
			var tongue_phase := sin(elapsed * 27.0 + tongue_side * 2.1 + side)
			var tongue_h := plume_h * (0.46 + 0.16 * tongue_phase)
			var tongue_center := base + Vector2(tongue_side * plume_w * (0.42 + 0.22 * rise), -tongue_h * 0.5 + 4.0)
			_draw_stretched_glow(canvas, glow_texture, tongue_center, Vector2(plume_w * 0.62, tongue_h * 1.1), Color(1.0, 0.30, 0.05), fade * 0.62)
			_draw_stretched_glow(canvas, glow_texture, tongue_center + Vector2(0.0, tongue_h * 0.14), Vector2(plume_w * 0.34, tongue_h * 0.7), Color(1.0, 0.74, 0.26), fade * 0.80)
		# 점화 폭발: 처음 0.1초에 광선과 백열 코어가 터진다.
		var ignition := base + Vector2(0.0, -10.0)
		ImpactFlareTextureCache.draw_burst(canvas, ignition, lerpf(44.0, 118.0, rise), Color(1.0, 0.82, 0.38), minf(1.0, flash * 0.98 + fade * 0.28))
		ImpactFlareTextureCache.draw_glow(canvas, ignition, lerpf(26.0, 50.0, rise), Color(1.0, 0.98, 0.88), flash)
		ImpactFlareTextureCache.draw_sparkle(canvas, ignition, lerpf(20.0, 42.0, rise), Color(1.0, 0.97, 0.84), flash * 0.9)
		# 튀어오르는 불티: 부채꼴로 위로 발사되고 중력에 끌린다.
		for index in range(BLAST_SECONDARY_EMBER_COUNT):
			var seed_value := float(index) * 1.618 + (0.0 if side > 0.0 else 3.3)
			var h1 := fposmod(sin(seed_value * 12.9898) * 43758.5453, 1.0)
			var h2 := fposmod(seed_value * 0.731, 1.0)
			var h3 := fposmod(seed_value * 0.437, 1.0)
			var angle := -PI * 0.5 + (h1 - 0.5) * 1.5 + side * 0.12
			var speed := 220.0 + 240.0 * h2
			var ember_pos := base + Vector2(cos(angle), sin(angle)) * speed * elapsed + Vector2(0.0, 300.0 * elapsed * elapsed)
			var ember_alpha := fade * (0.60 + 0.40 * h3)
			var ember_color := Color(1.0, 0.60, 0.16) if index % 3 != 0 else Color(1.0, 0.94, 0.70)
			ImpactFlareTextureCache.draw_glow(canvas, ember_pos, 8.0 + 6.0 * h3, Color(1.0, 0.34, 0.06), ember_alpha * 0.60)
			ImpactFlareTextureCache.draw_sparkle(canvas, ember_pos, 4.0 + 4.0 * h2, ember_color, ember_alpha)
	if secondary_blast_vfx_hit:
		var hit_center := secondary_blast_vfx_hit_pos + shake_offset
		ImpactFlareTextureCache.draw_glow(canvas, hit_center, lerpf(44.0, 84.0, ratio), Color(1.0, 0.44, 0.10), fade * 0.62)
		ImpactFlareTextureCache.draw_burst(canvas, hit_center, lerpf(40.0, 104.0, ratio), Color(1.0, 0.88, 0.52), fade * 0.86)
		ImpactFlareTextureCache.draw_glow(canvas, hit_center, lerpf(26.0, 52.0, ratio), Color(1.0, 0.97, 0.82), fade * 0.80)


func _draw_stretched_glow(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, color: Color, alpha: float) -> void:
	if texture == null or alpha <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	canvas.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, Color(color.r, color.g, color.b, alpha))


func _start_blade_burst(position: Vector2, direction: int) -> void:
	blade_burst_active = true
	blade_burst_elapsed_seconds = 0.0
	blade_burst_pos = position
	blade_burst_direction = -1 if direction < 0 else 1


func _clear_blade_burst() -> void:
	blade_burst_active = false
	blade_burst_elapsed_seconds = 0.0
	blade_burst_pos = Vector2.ZERO
	blade_burst_direction = 1


func _start_blast_vfx(origin: Vector2, hit_pos: Vector2, hit: bool) -> void:
	blast_vfx_active = true
	blast_vfx_elapsed_seconds = 0.0
	blast_vfx_origin = origin
	blast_vfx_hit = hit
	blast_vfx_hit_pos = hit_pos if hit else origin


func _clear_blast_vfx() -> void:
	_clear_primary_blast_vfx()
	_clear_secondary_blast_vfx()
	secondary_blast_pending = false
	secondary_blast_delay_elapsed_seconds = 0.0
	secondary_blast_center = Vector2.ZERO
	secondary_blast_primary_hit = false


func _clear_primary_blast_vfx() -> void:
	blast_vfx_active = false
	blast_vfx_elapsed_seconds = 0.0
	blast_vfx_origin = Vector2.ZERO
	blast_vfx_hit = false
	blast_vfx_hit_pos = Vector2.ZERO
	_hide_blast_fx_host()


func _arm_secondary_blast(player_center: Vector2, primary_hit: bool) -> void:
	secondary_blast_pending = true
	secondary_blast_delay_elapsed_seconds = 0.0
	secondary_blast_center = player_center
	secondary_blast_primary_hit = primary_hit


func _start_secondary_blast_vfx(origin: Vector2, hit_pos: Vector2, hit: bool) -> void:
	secondary_blast_vfx_active = true
	secondary_blast_vfx_elapsed_seconds = 0.0
	secondary_blast_vfx_origin = origin
	secondary_blast_vfx_hit = hit
	secondary_blast_vfx_hit_pos = hit_pos if hit else origin


func _clear_secondary_blast_vfx() -> void:
	secondary_blast_vfx_active = false
	secondary_blast_vfx_elapsed_seconds = 0.0
	secondary_blast_vfx_origin = Vector2.ZERO
	secondary_blast_vfx_hit = false
	secondary_blast_vfx_hit_pos = Vector2.ZERO


func _clear_blade_action_state(clear_slash_clock: bool = true) -> void:
	if clear_slash_clock:
		slash_animation_elapsed_seconds = 0.0
		slash_presentation_active = false
	blade_active = false
	blade_pos = Vector2.ZERO
	blade_previous_pos = Vector2.ZERO
	blade_origin_player_center_x = 0.0
	blade_direction = 1


func _is_slash_animation_visible() -> bool:
	return (
		state in [STATE_SLASH, STATE_BLADE_FLIGHT, STATE_RETURN]
		and slash_presentation_active
		and slash_animation_elapsed_seconds < SLASH_ANIMATION_SECONDS
	)


func _get_slash_animation_frame() -> int:
	return clampi(int(floor(slash_animation_elapsed_seconds / SLASH_FRAME_SECONDS)), 0, SLASH_FRAME_COUNT - 1)


func _uses_infiltration_ball_slow() -> bool:
	return state in [STATE_INFILTRATING, STATE_FUSE, STATE_SLASH, STATE_BLADE_FLIGHT]


func _blade_tip_rect(tip: Vector2, direction: int, size: Vector2) -> Rect2:
	var x := tip.x - size.x if direction > 0 else tip.x
	return Rect2(Vector2(x, tip.y - size.y * 0.5), size)


func _draw_directional_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	source_rect: Rect2,
	target_rect: Rect2,
	direction: int,
	modulate: Color
) -> void:
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var points := PackedVector2Array([
		target_rect.position,
		Vector2(target_rect.end.x, target_rect.position.y),
		target_rect.end,
		Vector2(target_rect.position.x, target_rect.end.y),
	])
	var uv_min := Vector2(source_rect.position.x / texture_size.x, source_rect.position.y / texture_size.y)
	var uv_max := Vector2(source_rect.end.x / texture_size.x, source_rect.end.y / texture_size.y)
	var flip_h := direction < 0
	var uvs := PackedVector2Array([
		Vector2(uv_max.x, uv_min.y) if flip_h else Vector2(uv_min.x, uv_min.y),
		Vector2(uv_min.x, uv_min.y) if flip_h else Vector2(uv_max.x, uv_min.y),
		Vector2(uv_min.x, uv_max.y) if flip_h else Vector2(uv_max.x, uv_max.y),
		Vector2(uv_max.x, uv_max.y) if flip_h else Vector2(uv_min.x, uv_max.y),
	])
	var colors := PackedColorArray([modulate, modulate, modulate, modulate])
	canvas.draw_polygon(points, colors, uvs, texture)


func _commit_blast(config: Dictionary, deps: Dictionary) -> bool:
	var centers := _combat_centers(config)
	var player_center: Vector2 = centers.get("player", current_pos)
	var boss_center: Vector2 = centers.get("boss", Vector2.ZERO)
	var hit := absf(boss_center.x - player_center.x) <= BLAST_RANGE_X
	_start_blast_vfx(_presentation_body_center(config), boss_center, hit)
	_arm_secondary_blast(player_center, hit)
	_trigger_blast_feedback(deps, hit)
	if not hit:
		return false
	_apply_blast_stun(deps, signf(boss_center.x - player_center.x))
	return true


func _commit_secondary_blast(config: Dictionary, deps: Dictionary) -> void:
	var boss_center: Vector2 = _combat_centers(config).get("boss", Vector2.ZERO)
	var in_range := absf(boss_center.x - secondary_blast_center.x) <= BLAST_SECONDARY_RANGE_X
	var hit := in_range and not secondary_blast_primary_hit
	var origin := blast_vfx_origin if blast_vfx_active else secondary_blast_center
	_start_secondary_blast_vfx(origin, boss_center, hit)
	_trigger_blast_feedback(deps, hit, BLAST_SECONDARY_SHAKE_AMOUNT, BLAST_SECONDARY_SHAKE_HIT_INTENSITY, BLAST_SECONDARY_SHAKE_MISS_INTENSITY)
	if not hit:
		return
	last_action_hit = true
	_apply_blast_stun(deps, signf(boss_center.x - secondary_blast_center.x))


func _apply_blast_stun(deps: Dictionary, knockback_dir: float) -> void:
	if is_zero_approx(knockback_dir):
		knockback_dir = float(facing_dir)
	var knockback_vel := knockback_dir * KNOCKBACK_VELOCITY
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null and status_effect_state.has_method("apply_status"):
		status_effect_state.apply_status("boss", "stun", STUN_FRAMES, {
			"knockback_vel": knockback_vel,
			"knockback_frames": KNOCKBACK_FRAMES,
			"knockback_decay_per_frame": KNOCKBACK_DECAY,
			"knockback_stop_threshold": 0.3,
			"knockback_active": true,
			"cleansable": true,
		}, SKILL_ID)


func _trigger_blast_feedback(
	deps: Dictionary,
	hit: bool,
	amount: float = BLAST_SHAKE_AMOUNT,
	hit_intensity: float = BLAST_SHAKE_HIT_INTENSITY,
	miss_intensity: float = BLAST_SHAKE_MISS_INTENSITY
) -> void:
	var feedback: Object = deps.get("feedback", null)
	if feedback == null:
		return
	var intensity := hit_intensity if hit else miss_intensity
	if feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(amount, intensity)
	elif feedback.has_method("set_screen_shake"):
		feedback.set_screen_shake(amount, intensity)


func _combat_centers(config: Dictionary) -> Dictionary:
	var player_size := _vector2(config.get("player_paddle_size", Vector2(float(config.get("paddle_width", 155.0)), float(config.get("paddle_height", 50.0)))), Vector2(155.0, 50.0))
	var boss_pos := _vector2(config.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var boss_size := _vector2(config.get("boss_paddle_size", Vector2(float(config.get("boss_paddle_width", 100.0)), float(config.get("boss_hitbox_height", 40.0)))), Vector2(100.0, 40.0))
	return {"player": current_pos + player_size * 0.5, "boss": boss_pos + boss_size * 0.5}


func _presentation_body_center(config: Dictionary) -> Vector2:
	var gameplay_center: Vector2 = _combat_centers(config).get("player", current_pos)
	return gameplay_center + Vector2(0.0, maxf(0.0, INFILTRATION_VISUAL_MIN_Y - current_pos.y))


func _ball_arrival_return_pos(config: Dictionary) -> Vector2:
	if not config.has("ball_pos") or not (config.get("ball_pos") is Vector2):
		return entry_pos
	var ball_center: Vector2 = config.get("ball_pos", Vector2.ZERO)
	var paddle_width := maxf(1.0, float(config.get("paddle_width", config.get("player_paddle_width", 155.0))))
	var width := maxf(paddle_width, float(config.get("width", 760.0)))
	var play_left := clampf(float(config.get("play_left", 0.0)), 0.0, width - paddle_width)
	var play_right := clampf(float(config.get("play_right", width)), play_left + paddle_width, width)
	var predicted_center_x := ball_center.x
	var ball_velocity_value: Variant = config.get("ball_vel", null)
	if ball_velocity_value is Vector2:
		var ball_velocity: Vector2 = ball_velocity_value
		var ball_radius := maxf(0.5, float(config.get("ball_size", 28.6)) * 0.5)
		var hitbox_padding := maxf(0.0, float(config.get("hitbox_padding", 5.0)))
		var player_intercept_y := entry_pos.y - hitbox_padding - ball_radius
		if ball_velocity.y > 0.001 and ball_center.y < player_intercept_y:
			# Wall-Leap slow and impact boost scale both velocity axes equally, so
			# they cancel from dx/dy. Predict geometrically to avoid double-slowing.
			var vertical_distance := player_intercept_y - ball_center.y
			var total_dx := ball_velocity.x * (vertical_distance / ball_velocity.y)
			predicted_center_x = _reflect_ball_center_x(
				ball_center.x,
				total_dx,
				play_left + ball_radius,
				play_right - ball_radius
			)
	var target_x := clampf(predicted_center_x - paddle_width * 0.5, play_left, play_right - paddle_width)
	return Vector2(target_x, entry_pos.y)


func _reflect_ball_center_x(x: float, total_dx: float, left: float, right: float) -> float:
	var span := right - left
	if span <= 0.001:
		return (left + right) * 0.5
	var phase := fposmod(clampf(x, left, right) - left + total_dx, span * 2.0)
	if phase <= span:
		return left + phase
	return right - (phase - span)


func _handled_result(special_gauge: float, activated: bool, collision_cooldown: float = -1.0) -> Dictionary:
	var result := {
		"handled": true,
		"activated": activated,
		"skill_name": SKILL_ID,
		"player_pos": current_pos,
		"player_speed": 0.0,
		"special_gauge": maxf(0.0, special_gauge),
	}
	if collision_cooldown >= 0.0:
		result["player_collision_cooldown"] = collision_cooldown
	return result


func _arc_position(from: Vector2, to: Vector2, ratio: float) -> Vector2:
	var t := clampf(ratio, 0.0, 1.0)
	var travel := to - from
	if travel.is_zero_approx():
		return from
	# A quadratic side bow remains visible even though the approved landing X is
	# identical to the entry X. The endpoints stay exact and uncapped.
	var arc_normal := Vector2(-travel.y, travel.x).normalized()
	return from.lerp(to, t) + arc_normal * (4.0 * t * (1.0 - t) * TWEEN_ARC_HEIGHT)


func _suppress_primary_pointer_until_release(deps: Dictionary) -> void:
	var registry: Object = deps.get("registry", null)
	var input_reader: Object = _peek(registry, "viper_input_reader")
	if input_reader != null and input_reader.has_method("suppress_primary_pointer_until_release"):
		input_reader.suppress_primary_pointer_until_release()


func _play_entry_sound(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_viper_backstep"):
		audio.play_viper_backstep()


func _play_return_sound(deps: Dictionary) -> bool:
	var audio: Object = deps.get("audio", null)
	if audio == null or not audio.has_method("play_viper_backstep"):
		return false
	audio.play_viper_backstep()
	return true


func _play_slash_sound(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_viper_venom_attack"):
		audio.play_viper_venom_attack()


func _play_blast_sound(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_grenade_explosion"):
		audio.play_grenade_explosion()


func _play_fuse_sound(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_viper_wall_leap_fuse"):
		audio.play_viper_wall_leap_fuse()
		_fuse_sound_active = true


func _stop_cancelled_fuse_sound(deps: Dictionary) -> void:
	if not _fuse_sound_active:
		return
	_fuse_sound_active = false
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("stop_viper_wall_leap_fuse"):
		audio.stop_viper_wall_leap_fuse()


func _stage3_gameplay_hold_active(stage3_state: Object) -> bool:
	if stage3_state == null:
		return false
	if stage3_state.has_method("is_psychoball_hitstop_active") and bool(stage3_state.is_psychoball_hitstop_active()):
		return true
	if stage3_state.has_method("is_kuromi_awakening_active") and bool(stage3_state.is_kuromi_awakening_active()):
		return true
	return stage3_state.has_method("is_kuromi_ball_hidden") and bool(stage3_state.is_kuromi_ball_hidden())


func _round_waiting(round_state: Object) -> bool:
	return round_state != null and round_state.has_method("is_waiting_for_serve") and bool(round_state.is_waiting_for_serve())


func _dash_busy(dash_state: Object) -> bool:
	if dash_state == null or not dash_state.has_method("get_snapshot"):
		return false
	var snapshot: Variant = dash_state.get_snapshot()
	return snapshot is Dictionary and (bool(snapshot.get("active", false)) or bool(snapshot.get("recovering", false)))


func _peek(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if typeof(value) != TYPE_OBJECT or not is_instance_valid(value):
		return null
	return value as Object


func _vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback

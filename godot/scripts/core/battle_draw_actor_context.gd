extends RefCounted

const MonkeyCombatArt := preload("res://scripts/tower_ascent/tower_monkey_combat_art.gd")

const BattleContextReader := preload("res://scripts/core/battle_context_reader.gd")
const BossEnragedTransformationVisual := preload("res://scripts/status/boss_enraged_transformation_visual.gd")
const ResultContext := preload("res://scripts/core/battle_draw_actor_result_context.gd")
const BattleDrawActorCustomizationContext := preload("res://scripts/core/battle_draw_actor_customization_context.gd")
const BattleDrawActorCommandoContext := preload("res://scripts/core/battle_draw_actor_commando_context.gd")
const BattleDrawActorStageContext := preload("res://scripts/core/battle_draw_actor_stage_context.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const ViperHoverSheetOverride := preload("res://scripts/core/viper_hover_sheet_override.gd")
const SanjeokCombatArt := preload("res://scripts/tower_ascent/tower_sanjeok_combat_art.gd")
const SanjeokMapArt := preload("res://scripts/tower_ascent/tower_sanjeok_map_art.gd")

const PLAYER_DIRECTIONAL_WALK_FRAME_COUNT := 8
const PLAYER_DIRECTIONAL_WALK_GRID_COLS := 4
const PLAYER_DIRECTIONAL_DASH_FRAME_COUNT := 8
const PLAYER_DIRECTIONAL_DASH_GRID_COLS := 4
const PLAYER_IDLE_FRAME_COUNT := 8
const PLAYER_IDLE_GRID_COLS := 4
const PLAYER_IDLE_GRID_ROWS := 2
const BLACKSMITH_PLAYER_DRAW_SIZE := Vector2(128.0, 128.0)
const BOSS_WALK_FRAME_COUNT := 16
const BOSS_WALK_GRID_COLS := 4
const PLAYER_DIRECTIONAL_ATTACK_ANIM_DURATION := 0.72
const PLAYER_LEGACY_ATTACK_ANIM_DURATION := 0.40
const BLACKSMITH_THOR_SHIELD_ANIM_SECONDS := 0.70
const BLACKSMITH_THOR_SHIELD_DEPLOY_FRAME_COUNT := 16

var character_runtime: Object = PlayerCharacterRuntime.new()
var customization_context: Object = BattleDrawActorCustomizationContext.new()
var commando_context: Object = BattleDrawActorCommandoContext.new()
var stage_context: Object = BattleDrawActorStageContext.new()


func build(context: Dictionary, deps: Dictionary, perf_logger: Object = null) -> Dictionary:
	var actor_sample_start: int = _perf_begin(perf_logger)
	var current_stage: int = int(context.get("current_stage", 1))
	var character_type: String = character_runtime.normalize(context.get("selected_character_type", PlayerCharacterRuntime.SMASHER))
	var is_viper: bool = character_type == PlayerCharacterRuntime.VIPER
	var is_commando: bool = character_type == PlayerCharacterRuntime.COMMANDO
	var is_smasher: bool = character_type == PlayerCharacterRuntime.SMASHER
	var is_optimus: bool = character_type == PlayerCharacterRuntime.OPTIMUS
	var is_blacksmith: bool = character_type == PlayerCharacterRuntime.BLACKSMITH
	var animation_state = deps.get("animation_state", null)
	var animation_context: Dictionary = animation_state.get_draw_context() if animation_state != null else {}
	var boss_ai_state = deps.get("boss_ai_state", null)
	var boss_dash_context: Dictionary = boss_ai_state.get_dash_draw_context() if boss_ai_state != null and boss_ai_state.has_method("get_dash_draw_context") else {}
	var stage1_boss_variant: String = _normalize_stage1_boss_variant(context.get("stage1_boss_variant", "dalji"))

	stage_context.capture_sources(current_stage, stage1_boss_variant, deps)

	var active_item_runtime = deps.get("active_item_runtime", null)
	var active_item_context: Dictionary = active_item_runtime.get_actor_draw_context() if _should_read_actor_draw_context(active_item_runtime) else {}
	var mythic_item_runtime = deps.get("mythic_item_runtime", null)
	var mythic_item_context: Dictionary = mythic_item_runtime.get_actor_draw_context() if _should_read_actor_draw_context(mythic_item_runtime) else {}
	var status_effect_state = deps.get("status_effect_state", null)
	var status_effect_context: Dictionary = status_effect_state.get_actor_draw_context() if status_effect_state != null and status_effect_state.has_method("get_actor_draw_context") else {}
	var player_draw_pos: Vector2 = _get_vector2(context, "player_pos", Vector2.ZERO)
	var player_draw_size: Vector2 = _get_vector2(context, "player_paddle_size", Vector2.ZERO)
	var boss_current_pos: Vector2 = _get_vector2(context, "boss_pos", Vector2.ZERO)
	var boss_draw_pos: Vector2 = _get_render_boss_pos(context, boss_current_pos)

	var warp_gate_context: Dictionary = {}
	var smasher_wheel_context: Dictionary = {}
	var smasher_void_phantom_context: Dictionary = {}
	# Ghost-smashing possession: Mika is sucked into the ball, so the field
	# paddle is hidden while riding and streaks home on the boss return.
	var ghost_possession_paddle_hidden: bool = false
	var ghost_possession_player_override: Dictionary = {}
	if is_smasher:
		var warp_gate_state = deps.get("smasher_warp_gate_state", null)
		warp_gate_context = warp_gate_state.get_actor_draw_context(player_draw_pos, player_draw_size) if warp_gate_state != null and warp_gate_state.has_method("get_actor_draw_context") else {}
		var smasher_wheel_state = deps.get("smasher_wheel_state", null)
		var smasher_actor_current_msec: int = int(context.get("current_msec", -1))
		smasher_wheel_context = smasher_wheel_state.get_actor_draw_context(smasher_actor_current_msec) if smasher_wheel_state != null and smasher_wheel_state.has_method("get_actor_draw_context") else {}
		var smasher_void_phantom_state = deps.get("smasher_void_phantom_state", null)
		smasher_void_phantom_context = smasher_void_phantom_state.get_actor_draw_context() if smasher_void_phantom_state != null and smasher_void_phantom_state.has_method("get_actor_draw_context") else {}
		var power_smash_state = deps.get("power_state", null)
		if power_smash_state == null:
			power_smash_state = deps.get("smasher_power_smash_state", null)
		if power_smash_state != null and power_smash_state.has_method("is_ghost_possession_paddle_hidden"):
			ghost_possession_paddle_hidden = bool(power_smash_state.is_ghost_possession_paddle_hidden())
			ghost_possession_player_override = power_smash_state.get_ghost_possession_player_override()

	var commando_firearm_context: Dictionary = {}
	var commando_current_weapon_id: String = "pistol"
	if is_commando:
		var commando_firearm_runtime = deps.get("commando_firearm_runtime", null)
		commando_firearm_context = commando_firearm_runtime.get_actor_draw_context() if commando_firearm_runtime != null and commando_firearm_runtime.has_method("get_actor_draw_context") else {}
		var commando_weapon_controller_obj = deps.get("commando_weapon_controller", null)
		if commando_weapon_controller_obj != null and "current_weapon_id" in commando_weapon_controller_obj:
			commando_current_weapon_id = String(commando_weapon_controller_obj.current_weapon_id)

	var viper_jetpack_context: Dictionary = {}
	var viper_skill_context: Dictionary = {}
	if is_viper:
		var viper_jetpack_state = deps.get("viper_jetpack_state", null)
		viper_jetpack_context = viper_jetpack_state.get_actor_draw_context() if viper_jetpack_state != null and viper_jetpack_state.has_method("get_actor_draw_context") else {}
		var viper_skill_runtime = deps.get("viper_skill_runtime", null)
		viper_skill_context = viper_skill_runtime.get_actor_draw_context() if viper_skill_runtime != null and viper_skill_runtime.has_method("get_actor_draw_context") else {}
	_perf_end(perf_logger, "context.actor.sources", actor_sample_start)

	actor_sample_start = _perf_begin(perf_logger)
	var texture_sample_start: int = _perf_begin(perf_logger)
	var dash_context: Dictionary = _get_dict(context.get("dash_snapshot", {}))
	var textures: Dictionary = _get_dict(context.get("textures", {}))
	var boss_result_context: Dictionary = ResultContext.get_boss_result_context(deps, current_stage)
	var revival_beat_state = deps.get("defeat_continue_revival_beat_state", null)
	var revival_result_context: Dictionary = revival_beat_state.get_actor_draw_context() if _should_read_actor_draw_context(revival_beat_state) else {}
	var victory_loot_state = deps.get("victory_loot_phase_state", null)
	var victory_loot_result_context: Dictionary = victory_loot_state.get_actor_draw_context() if _should_read_actor_draw_context(victory_loot_state) else {}
	var combined_result_context := boss_result_context.duplicate(true)
	combined_result_context.merge(revival_result_context, true)
	combined_result_context.merge(victory_loot_result_context, true)
	# 최종 승리 파워로스 비트: 보스 렌더 위치에 진동 오프셋을 컨텍스트 레벨에서
	# 일괄 적용한다(스테이지 렌더러 무관).
	boss_draw_pos += _get_vector2(combined_result_context, "boss_power_loss_shake_offset", Vector2.ZERO)
	# 탑 분노 전투 시작 변신: 떨림 구간에 보스를 부들부들 떤다(그리기 위치만, 판정 위치는 그대로).
	boss_draw_pos += BossEnragedTransformationVisual.tremble_offset(float(context.get("boss_enraged_transformation_progress", -1.0)))
	combined_result_context["stage1_boss_variant"] = str(context.get("stage1_boss_variant", "dalji"))
	var result_state_active: bool = ResultContext.has_result_state(combined_result_context)
	_perf_end(perf_logger, "context.actor.textures.base", texture_sample_start)
	if result_state_active:
		texture_sample_start = _perf_begin(perf_logger)
		textures = ResultContext.sync_cached_result_textures(
			textures,
			deps.get("battle_resources", null),
			character_type,
			current_stage,
			combined_result_context
		)
		_perf_end(perf_logger, "context.actor.textures.result_cache", texture_sample_start)
	texture_sample_start = _perf_begin(perf_logger)
	var player_render_context: Dictionary = character_runtime.get_player_render_context(character_type)
	var use_smasher_textures: bool = bool(player_render_context.get("use_smasher_sprite_textures", true))
	var player_sprite_texture: Variant = _get_value(textures, "player_sprite_texture") if use_smasher_textures else null
	if is_viper:
		player_sprite_texture = _get_value(textures, "viper_player_sprite_texture")
	elif is_commando:
		player_sprite_texture = _get_value(textures, "commando_player_walk_back_sheet")
	elif is_blacksmith:
		player_sprite_texture = _get_value(textures, "blacksmith_player_idle_sheet")
	var player_walk_left_texture: Variant = _get_value(textures, "player_walk_left_texture") if use_smasher_textures else null
	var player_walk_right_texture: Variant = _get_value(textures, "player_walk_right_texture") if use_smasher_textures else null
	var player_dash_left_texture: Variant = _get_value(textures, "player_dash_left_texture") if use_smasher_textures else null
	var player_dash_right_texture: Variant = _get_value(textures, "player_dash_right_texture") if use_smasher_textures else null
	# 활주 후딜 복귀 시트(2026-09-20): 한미량·세린은 전용 시트, 없는 캐릭터는 렌더러가 활주 시트를 되감는다.
	var player_dash_recover_left_texture: Variant = _get_value(textures, "player_dash_recover_left_texture") if use_smasher_textures else null
	var player_dash_recover_right_texture: Variant = _get_value(textures, "player_dash_recover_right_texture") if use_smasher_textures else null
	if not use_smasher_textures:
		if is_commando:
			player_walk_left_texture = _get_value(textures, "commando_player_walk_left_sheet")
			player_walk_right_texture = _get_value(textures, "commando_player_walk_right_sheet")
			# 호란 활주 = 스프린트 런지 시트 + 후딜 복귀 시트(2026-09-22). 없으면 옛 동작(걷기 시트).
			player_dash_left_texture = _get_value(textures, "commando_player_dash_left_sheet")
			player_dash_right_texture = _get_value(textures, "commando_player_dash_right_sheet")
			player_dash_recover_left_texture = _get_value(textures, "commando_player_dash_recover_left_sheet")
			player_dash_recover_right_texture = _get_value(textures, "commando_player_dash_recover_right_sheet")
		elif is_viper:
			player_walk_left_texture = _get_value(textures, "viper_player_walk_left_sheet")
			player_walk_right_texture = _get_value(textures, "viper_player_walk_right_sheet")
			# 세린 활주 = 슬라이딩 태클 시트(2026-09-20). 없으면 달리기 시트 폴백(옛 동작).
			player_dash_left_texture = _get_value(textures, "viper_player_dash_left_sheet")
			player_dash_right_texture = _get_value(textures, "viper_player_dash_right_sheet")
			player_dash_recover_left_texture = _get_value(textures, "viper_player_dash_recover_left_sheet")
			player_dash_recover_right_texture = _get_value(textures, "viper_player_dash_recover_right_sheet")
		elif is_optimus:
			player_walk_left_texture = _get_value(textures, "optimus_player_walk_left_sheet")
			player_walk_right_texture = _get_value(textures, "optimus_player_walk_right_sheet")
		elif is_blacksmith:
			player_walk_left_texture = _get_value(textures, "blacksmith_player_walk_left_sheet")
			player_walk_right_texture = _get_value(textures, "blacksmith_player_walk_right_sheet")
			player_dash_left_texture = _get_value(textures, "blacksmith_player_dash_left_sheet")
			player_dash_right_texture = _get_value(textures, "blacksmith_player_dash_right_sheet")
	var has_player_directional_walk_sheet: bool = (use_smasher_textures or is_commando or is_viper or is_optimus or is_blacksmith) and (
		player_walk_left_texture is Texture2D
		or player_walk_right_texture is Texture2D
	)
	var has_player_directional_dash_sheet: bool = (use_smasher_textures or is_blacksmith or is_viper or is_commando) and (
		player_dash_left_texture is Texture2D
		or player_dash_right_texture is Texture2D
	)
	_perf_end(perf_logger, "context.actor.textures.player_core", texture_sample_start)
	texture_sample_start = _perf_begin(perf_logger)
	var commando_attack_sheet: Variant = _get_value(textures, "commando_player_attack_sheet") if is_commando else null
	var commando_pistol_fire_sheet: Variant = _get_value(textures, "commando_player_pistol_fire_sheet") if is_commando else null
	var commando_radio_call_sheet: Variant = _get_value(textures, "commando_player_radio_call_sheet") if is_commando else null
	var commando_weapon_fire_state: Dictionary = _get_dict(commando_firearm_context.get("commando_firearm_weapon_fire_sheet_state", {})) if is_commando else {}
	var commando_weapon_fire_id: String = str(commando_weapon_fire_state.get("weapon_id", ""))
	var commando_weapon_fire_sheet: Variant = commando_context.get_weapon_fire_sheet(textures, commando_weapon_fire_id) if is_commando else null
	# 트윈스틱 조준(2026-09-22): 회화 조준 시트가 로드돼 있으면 옛 발사 시트를 쓰지 않는다 — 몸은
	# 조준 자세 그대로, 오버레이 반동 + 런타임 총구 섬광이 발사를 표현한다. 2026-09-23 부터는
	# 벽력완구 발사·질려포통 설치·화조뢰 조종 시트도 같다(옛 시트는 은퇴한 옛 캐릭터를 그린다).
	var commando_aim_sheets_loaded: bool = is_commando and _get_value(textures, "commando_player_aim_idle_center_sheet") is Texture2D
	var commando_weapon_fire_active: bool = (
		is_commando
		and bool(commando_weapon_fire_state.get("active", false))
		and commando_weapon_fire_sheet is Texture2D
		and not commando_aim_sheets_loaded
	)
	var commando_weapon_fire_frame: int = commando_context.get_weapon_fire_frame(commando_weapon_fire_state) if commando_weapon_fire_active else 0
	var pistol_state_dict: Dictionary = _get_dict(commando_firearm_context.get("commando_firearm_pistol_state", {})) if is_commando else {}
	var pistol_fire_delay_frames: float = float(pistol_state_dict.get("fire_delay_frames", 0.0))
	var pistol_fire_delay_max_frames: float = max(1.0, float(pistol_state_dict.get("fire_delay_max_frames", 1.0)))
	var pistol_post_fire_frames: float = float(pistol_state_dict.get("post_fire_animation_frames", 0.0))
	var pistol_post_fire_max_frames: float = max(1.0, float(pistol_state_dict.get("post_fire_animation_max_frames", 1.0)))
	var commando_pistol_fire_active: bool = (
		is_commando
		and commando_pistol_fire_sheet is Texture2D
		and not commando_weapon_fire_active
		and not commando_aim_sheets_loaded
		and (pistol_fire_delay_frames > 0.0 or pistol_post_fire_frames > 0.0)
	)
	var commando_radio_call_source_active: bool = (
		is_commando
		and (
			commando_context.is_supply_radio_motion(deps)
			or commando_context.is_reload_radio_motion(deps)
			or commando_context.is_fire_support_radio_motion(commando_firearm_context)
		)
	)
	var commando_radio_call_active: bool = (
		commando_radio_call_source_active
		and commando_radio_call_sheet is Texture2D
		and not commando_weapon_fire_active
		and not commando_pistol_fire_active
	)
	var commando_radio_call_frame: int = (
		commando_context.get_radio_call_frame(context)
		if commando_radio_call_active
		else 0
	)
	var has_commando_attack_sheet: bool = is_commando and commando_attack_sheet is Texture2D
	var commando_attack_active: bool = (
		has_commando_attack_sheet
		and bool(animation_context.get("player_hit_active", false))
		and not commando_weapon_fire_active
		and not commando_pistol_fire_active
		and not commando_radio_call_active
	)
	var commando_pistol_fire_frame: int = 0
	if commando_pistol_fire_active:
		if pistol_fire_delay_frames > 0.0:
			# Windup phase: 24-frame delay maps onto sheet frames 0..3
			# (low-ready -> raise -> mid -> peak aim).
			var windup_progress: float = clamp(
				1.0 - pistol_fire_delay_frames / pistol_fire_delay_max_frames,
				0.0,
				1.0
			)
			commando_pistol_fire_frame = clamp(int(windup_progress * 4.0), 0, 3)
		else:
			# Post-shot phase: 18-frame window maps onto sheet frames 4..7
			# (muzzle flash -> smoke -> lower -> ready). Frame 4 fires on the
			# same tick `_play_fire_audio()` is triggered, so the visible
			# muzzle flash and gunshot.wav are aligned.
			var post_progress: float = clamp(
				1.0 - pistol_post_fire_frames / pistol_post_fire_max_frames,
				0.0,
				1.0
			)
			commando_pistol_fire_frame = clamp(4 + int(post_progress * 4.0), 4, 7)
	_perf_end(perf_logger, "context.actor.textures.commando", texture_sample_start)
	texture_sample_start = _perf_begin(perf_logger)
	var player_idle_sheet: Variant = _get_value(textures, "player_idle_back_sheet") if use_smasher_textures else null
	if not use_smasher_textures:
		if is_commando:
			player_idle_sheet = _get_value(textures, "commando_player_idle_sheet")
		elif is_viper:
			player_idle_sheet = _get_value(textures, "viper_player_idle_sheet")
		elif is_optimus:
			player_idle_sheet = _get_value(textures, "optimus_player_idle_sheet")
		elif is_blacksmith:
			player_idle_sheet = _get_value(textures, "blacksmith_player_idle_sheet")
	var has_player_idle_sheet: bool = player_idle_sheet is Texture2D
	var player_victory_sheet: Variant = _get_value(textures, "player_victory_sheet") if use_smasher_textures or is_viper or is_commando or is_blacksmith else null
	var has_player_victory_sheet: bool = player_victory_sheet is Texture2D
	var player_defeat_sheet: Variant = _get_value(textures, "player_defeat_sheet") if use_smasher_textures or is_viper or is_commando or is_blacksmith else null
	var has_player_defeat_sheet: bool = player_defeat_sheet is Texture2D
	var player_wheel_spin_sheet: Variant = _get_value(textures, "player_wheel_spin_sheet") if use_smasher_textures else null
	var has_player_wheel_spin_sheet: bool = player_wheel_spin_sheet is Texture2D
	var player_void_phantom_charge_sheet: Variant = _get_value(textures, "player_void_phantom_charge_sheet") if use_smasher_textures else null
	var has_player_void_phantom_charge_sheet: bool = player_void_phantom_charge_sheet is Texture2D
	var player_idle_sprite_texture: Variant = player_idle_sheet if has_player_idle_sheet else null
	if not has_player_idle_sheet:
		if use_smasher_textures:
			player_idle_sprite_texture = _get_value(textures, "player_idle_sprite_texture")
		elif is_viper:
			player_idle_sprite_texture = _get_value(textures, "viper_player_idle_sprite_texture")
	var player_hit_sprite_texture: Variant = _get_value(textures, "player_hit_sprite_texture") if use_smasher_textures else null
	var player_hit_left_strip_texture: Variant = _get_value(textures, "player_hit_left_strip_texture") if use_smasher_textures else (_get_value(textures, "viper_player_hit_left_strip_texture") if is_viper else null)
	var player_hit_right_strip_texture: Variant = _get_value(textures, "player_hit_right_strip_texture") if use_smasher_textures else (_get_value(textures, "viper_player_hit_right_strip_texture") if is_viper else null)
	var player_attack_left_sheet: Variant = _get_value(textures, "player_attack_left_sheet") if use_smasher_textures else (_get_value(textures, "viper_player_attack_left_sheet") if is_viper else (_get_value(textures, "optimus_player_attack_left_sheet") if is_optimus else (_get_value(textures, "blacksmith_player_attack_left_sheet") if is_blacksmith else null)))
	var player_attack_right_sheet: Variant = _get_value(textures, "player_attack_right_sheet") if use_smasher_textures else (_get_value(textures, "viper_player_attack_right_sheet") if is_viper else (_get_value(textures, "optimus_player_attack_right_sheet") if is_optimus else (_get_value(textures, "blacksmith_player_attack_right_sheet") if is_blacksmith else null)))
	var player_attack_sheet: Variant = _get_value(textures, "player_attack_sheet") if use_smasher_textures else null
	# 세린 칼 휘두르기(월담야습 좌클릭 / 검기파): 타격 변형 "viper_slash" 가 켜진 프레임에서만 기본 타격 시트 대신 그린다.
	var viper_slash_left_sheet: Variant = _get_value(textures, "viper_player_slash_left_sheet") if is_viper else null
	var viper_slash_right_sheet: Variant = _get_value(textures, "viper_player_slash_right_sheet") if is_viper else null
	var has_viper_slash_sheet: bool = is_viper and (viper_slash_left_sheet is Texture2D or viper_slash_right_sheet is Texture2D)
	var blacksmith_thor_shield_deploy_sheet: Variant = _get_value(textures, "blacksmith_player_thor_shield_deploy_sheet") if is_blacksmith else null
	var has_blacksmith_thor_shield_deploy_sheet: bool = blacksmith_thor_shield_deploy_sheet is Texture2D
	var blacksmith_thor_shield_stretch_texture: Variant = _get_value(textures, "blacksmith_thor_shield_stretch_texture") if is_blacksmith else null
	var has_blacksmith_thor_shield_stretch_texture: bool = blacksmith_thor_shield_stretch_texture is Texture2D
	var blacksmith_stun_sheet: Variant = _get_value(textures, "blacksmith_player_stun_sheet") if is_blacksmith else null
	var has_blacksmith_stun_sheet: bool = blacksmith_stun_sheet is Texture2D
	var blacksmith_guard_walk_left_sheet: Variant = _get_value(textures, "blacksmith_player_guard_walk_left_sheet") if is_blacksmith else null
	var blacksmith_guard_walk_right_sheet: Variant = _get_value(textures, "blacksmith_player_guard_walk_right_sheet") if is_blacksmith else null
	var blacksmith_thor_shield_open_ratio: float = _get_blacksmith_thor_shield_open_ratio(context)
	var blacksmith_thor_shield_deploy_active: bool = (
		is_blacksmith
		and has_blacksmith_thor_shield_deploy_sheet
		and (
			bool(context.get("blacksmith_umbrella_open", false))
			or bool(context.get("blacksmith_umbrella_retracting", false))
			or blacksmith_thor_shield_open_ratio > 0.001
		)
	)
	var blacksmith_thor_shield_deploy_frame: int = clamp(
		int(round(blacksmith_thor_shield_open_ratio * float(BLACKSMITH_THOR_SHIELD_DEPLOY_FRAME_COUNT - 1))),
		0,
		BLACKSMITH_THOR_SHIELD_DEPLOY_FRAME_COUNT - 1
	)
	# 벼리 가드 걷기(2026-10-04): 실드를 다 펼쳐 가드가 섰고(접는 중·스윙 중 아님) 두 방향 시트가
	# 있을 때만 렌더러가 실제 이동(player_move_active)을 보고 게걸음 시트를 고른다. 들기·접기
	# 애니메이션과 스윙은 들기 시트가 그대로 몸을 맡는다.
	var blacksmith_guard_walk_ready: bool = (
		blacksmith_thor_shield_deploy_active
		and bool(context.get("blacksmith_umbrella_deployed", false))
		and not bool(context.get("blacksmith_umbrella_retracting", false))
		and not bool(context.get("blacksmith_umbrella_swing_active", false))
		and blacksmith_guard_walk_left_sheet is Texture2D
		and blacksmith_guard_walk_right_sheet is Texture2D
	)
	var viper_wall_cling_left_sheet: Variant = _get_value(textures, "viper_player_wall_cling_left_sheet") if is_viper else null
	var viper_wall_cling_right_sheet: Variant = _get_value(textures, "viper_player_wall_cling_right_sheet") if is_viper else null
	var has_viper_wall_cling_sheet: bool = is_viper and (viper_wall_cling_left_sheet is Texture2D or viper_wall_cling_right_sheet is Texture2D)
	var viper_wall_flight_left_sheet: Variant = _get_value(textures, "viper_player_wall_flight_left_sheet") if is_viper else null
	var viper_wall_flight_right_sheet: Variant = _get_value(textures, "viper_player_wall_flight_right_sheet") if is_viper else null
	var has_viper_wall_flight_sheet: bool = is_viper and (viper_wall_flight_left_sheet is Texture2D or viper_wall_flight_right_sheet is Texture2D)
	var viper_flying_kick_left_sheet: Variant = _get_value(textures, "viper_player_flying_kick_left_sheet") if is_viper else null
	var viper_flying_kick_right_sheet: Variant = _get_value(textures, "viper_player_flying_kick_right_sheet") if is_viper else null
	var has_viper_flying_kick_sheet: bool = is_viper and (viper_flying_kick_left_sheet is Texture2D or viper_flying_kick_right_sheet is Texture2D)
	var viper_tumble_sheet: Variant = _get_value(textures, "viper_player_tumble_sheet") if is_viper else null
	var has_viper_tumble_sheet: bool = is_viper and viper_tumble_sheet is Texture2D
	var viper_blade_fire_sheet: Variant = _get_value(textures, "viper_player_blade_fire_sheet") if is_viper else null
	var has_viper_blade_fire_sheet: bool = is_viper and viper_blade_fire_sheet is Texture2D
	var viper_throw_sheet: Variant = _get_value(textures, "viper_player_throw_sheet") if is_viper else null
	var has_viper_throw_sheet: bool = is_viper and viper_throw_sheet is Texture2D
	var viper_hover_left_sheet: Variant = _get_value(textures, "viper_player_hover_left_sheet") if is_viper else null
	var viper_hover_right_sheet: Variant = _get_value(textures, "viper_player_hover_right_sheet") if is_viper else null
	var has_viper_hover_sheet: bool = (
		is_viper
		and (viper_hover_left_sheet is Texture2D or viper_hover_right_sheet is Texture2D)
		and not ViperHoverSheetOverride.is_hover_sheet_force_disabled()
	)
	var viper_up_kick_left_sheet: Variant = _get_value(textures, "viper_player_up_kick_left_sheet") if is_viper else null
	var viper_up_kick_right_sheet: Variant = _get_value(textures, "viper_player_up_kick_right_sheet") if is_viper else null
	var has_viper_up_kick_sheet: bool = is_viper and (viper_up_kick_left_sheet is Texture2D or viper_up_kick_right_sheet is Texture2D)
	var viper_stun_sheet: Variant = _get_value(textures, "viper_player_stun_sheet") if is_viper else null
	var has_viper_stun_sheet: bool = is_viper and viper_stun_sheet is Texture2D
	var viper_confusion_sheet: Variant = _get_value(textures, "viper_player_confusion_sheet") if is_viper else null
	var has_viper_confusion_sheet: bool = is_viper and viper_confusion_sheet is Texture2D
	var viper_venom_edge_strike_sheet: Variant = _get_value(textures, "viper_player_venom_edge_strike_sheet") if is_viper else null
	var has_viper_venom_edge_strike_sheet: bool = is_viper and viper_venom_edge_strike_sheet is Texture2D
	_perf_end(perf_logger, "context.actor.textures.extra_sheets", texture_sample_start)
	_perf_end(perf_logger, "context.actor.textures", actor_sample_start)

	actor_sample_start = _perf_begin(perf_logger)
	var has_player_directional_attack_sheet: bool = (use_smasher_textures or is_viper or is_optimus or is_blacksmith) and (
		player_attack_left_sheet is Texture2D
		or player_attack_right_sheet is Texture2D
	)
	# 세린 기본 옆차기는 2026-09-20 부터 4x4 16f(더 역동적인 파워 킥). 칼 시트(월담야습/검기파)는
	# 4x2 8f 지만 자기 컨텍스트가 frame 0..7 만 내므로 같은 160px 셀·4열 슬라이스로 안전하다.
	var player_directional_attack_frame_count: int = 16 if (is_blacksmith or is_viper) else (8 if is_optimus else 16)
	var player_directional_attack_grid_rows: int = 4 if (is_blacksmith or is_viper) else (2 if is_optimus else 4)
	var has_player_legacy_attack_sheet: bool = use_smasher_textures and textures.get("player_attack_sheet", null) is Texture2D
	var _has_player_attack_sheet: bool = has_player_directional_attack_sheet or has_player_legacy_attack_sheet
	var player_speed: float = float(context.get("player_speed", 0.0))
	var dash_direction: float = float(dash_context.get("direction", 0.0))
	var player_walk_direction := -1 if player_speed < -0.2 or (abs(player_speed) <= 0.2 and dash_direction < 0.0) else 1
	var commando_b2_animation_state: String = commando_context.get_b2_animation_state(
		is_commando,
		player_speed,
		bool(dash_context.get("active", false)),
		player_walk_direction
	)
	var commando_b2_frame_index: int = commando_context.get_b2_frame_index(
		commando_b2_animation_state,
		animation_context
	)
	var commando_b2_frame_anchor: Dictionary = commando_context.get_frame_anchor(
		commando_b2_animation_state,
		commando_b2_frame_index
	) if is_commando else {}
	var commando_b2_weapon_pivot: Dictionary = commando_context.get_weapon_pivot(
		commando_current_weapon_id
	) if is_commando else {}
	var commando_b2_texture_key: String = String(commando_b2_weapon_pivot.get("texture_key", ""))
	var commando_b2_texture: Variant = _get_value(textures, commando_b2_texture_key) if is_commando else null
	var commando_b2_anchor: Vector2 = commando_context.resolve_b2_anchor(
		commando_b2_frame_anchor,
		commando_b2_weapon_pivot,
		commando_b2_animation_state
	)
	var commando_b2_renderable: bool = (
		is_commando
		and commando_b2_texture is Texture2D
		and commando_context.is_b2_overlay_renderable(
			commando_b2_animation_state,
			commando_b2_frame_index,
			commando_current_weapon_id
		)
	)
	var commando_b2_flip_h: bool = (
		commando_b2_renderable
		and commando_context.is_walk_left_animation(commando_b2_animation_state)
	)
	var player_base_hit_duration: float = float(animation_context.get(
		"player_hit_anim_duration",
		(
			PLAYER_DIRECTIONAL_ATTACK_ANIM_DURATION
			if has_player_directional_attack_sheet
			else (
				PLAYER_DIRECTIONAL_ATTACK_ANIM_DURATION
				if has_commando_attack_sheet
				else (PLAYER_LEGACY_ATTACK_ANIM_DURATION if has_player_legacy_attack_sheet else 0.36)
			)
		)
	))
	var player_effective_hit_duration: float = float(animation_context.get(
		"player_hit_effective_anim_duration",
		player_base_hit_duration
	))
	var player_customization_overlay_textures: Dictionary = customization_context.get_overlay_textures(
		context,
		textures
	)
	var player_customization_overlay_slots: Dictionary = customization_context.get_overlay_slots(
		context,
		player_customization_overlay_textures,
		character_type
	)
	var player_default_draw_size := Vector2(160.0, 160.0)
	var player_runtime_draw_size: Vector2 = BLACKSMITH_PLAYER_DRAW_SIZE if is_blacksmith else player_default_draw_size
	var _player_victory_frame_count: int = ResultContext.get_player_victory_frame_count(is_blacksmith, is_commando, is_smasher)
	var _player_victory_grid_cols: int = ResultContext.get_player_victory_grid_cols(is_blacksmith, is_commando, is_smasher)
	var _player_victory_frame_key: String = ResultContext.get_player_victory_frame_key(is_commando)
	var _player_defeat_frame_count: int = ResultContext.get_player_defeat_frame_count(is_blacksmith, is_viper, is_commando)
	var _player_defeat_grid_cols: int = ResultContext.get_player_defeat_grid_cols(is_blacksmith, is_viper, is_commando)
	var _player_defeat_frame_key: String = ResultContext.get_player_defeat_frame_key(is_viper)
	_perf_end(perf_logger, "context.actor.customization", actor_sample_start)

	actor_sample_start = _perf_begin(perf_logger)
	var player_energy_ratio: float = clampf(float(context.get(
		"player_energy_ratio",
		context.get("optimus_energy_ratio", 1.0)
	)), 0.0, 1.0)
	var boss_fallback_color := Color(1.0, 0.25, 0.25)
	var boss_fallback_color_light := Color(1.0, 0.45, 0.35)
	var boss_sprite_draw_size := Vector2(96.0, 112.0)
	var boss_visual_center_y_offset := 25.0
	if current_stage == 1 and stage1_boss_variant == "podo":
		boss_fallback_color = Color(100.0 / 255.0, 70.0 / 255.0, 40.0 / 255.0, 1.0)
		boss_fallback_color_light = Color(145.0 / 255.0, 112.0 / 255.0, 66.0 / 255.0, 1.0)
		boss_sprite_draw_size = Vector2(115.2, 134.4)
		boss_visual_center_y_offset = 30.0
	# Lingpet 난쟁이마술: centered render shrink. The renderer centers the sprite on
	# the (unshrunk) boss paddle center, so scaling boss_sprite_draw_size shrinks the
	# boss visually around that same center, matching the centered collision shrink.
	var boss_paddle_shrink_scale: float = clampf(float(context.get("boss_paddle_shrink_scale", 1.0)), 0.2, 1.0)
	if boss_paddle_shrink_scale < 0.999:
		boss_sprite_draw_size *= boss_paddle_shrink_scale
	var actor_context := {
		"boss_soul_ascension_hidden": bool(context.get("boss_soul_ascension_hidden", false)),
		"stage_boss_variant": str(context.get("stage_boss_variant", "")),
		# 탑 분노 전투 표시(기획서 결정 1): 보스 렌더러와 상태 오버레이가 읽는다.
		"enraged_boss_active": bool(context.get("enraged_boss_active", false)),
		# 탑 분노 전투 시작 변신: 터지기 전에는 평상 모습으로 그리고, 진행도로 떨림·변신 연출을 그린다.
		"boss_enraged_transformation_armed": bool(context.get("boss_enraged_transformation_armed", false)),
		"boss_enraged_transformation_progress": float(context.get("boss_enraged_transformation_progress", -1.0)),
		"stage3_alice_mirror_active": bool(context.get("stage3_alice_mirror_active", false)),
		"shake_offset": _get_vector2(context, "shake_offset", Vector2.ZERO),
		"width": float(context.get("width", 760.0)),
		"height": float(context.get("height", 750.0)),
		"game_offset": _get_vector2(context, "game_offset", Vector2.ZERO),
		"game_size": _get_vector2(context, "game_size", Vector2(float(context.get("width", 760.0)), float(context.get("height", 750.0)))),
		"render_scale": max(0.001, float(context.get("render_scale", 1.0))),
		"current_stage": int(context.get("current_stage", 1)),
		"stage1_boss_variant": stage1_boss_variant,
		# 날씨는 actor 레이어에서도 필요하다(소나기 젖음 오버레이가 플레이어
		# 스프라이트 알파를 마스크로 쓰기 때문). actor_context 는 상위 draw
		# context 를 통째로 복사하지 않는 명시 리터럴이라 키를 직접 실어야 한다.
		"weather_type": str(context.get("weather_type", "")),
		"weather_event_active": bool(context.get("weather_event_active", false)),
		# 프레임당 한 번 샘플된 시계. 젖음 envelope 처럼 delta 를 쓰는 actor 레이어
		# 오버레이가 호출마다 `Time.get_ticks_msec()` 를 다시 읽지 않게 한다.
		"current_msec": int(context.get("current_msec", -1)),
		"play_left": float(context.get("play_left", 0.0)),
		"play_right": float(context.get("play_right", 760.0)),
		"ball_active": bool(context.get("ball_active", false)),
		"ball_pos": _get_vector2(context, "ball_pos", Vector2.ZERO),
		"ball_vel": _get_vector2(context, "ball_vel", Vector2.ZERO),
		"ball_size": float(context.get("ball_size", 28.6)),
		"selected_character_type": character_type,
		"player_customization_overlays_enabled": bool(context.get("player_customization_overlays_enabled", true)),
		"player_customization_debug_overlay_enabled": bool(context.get("player_customization_debug_overlay_enabled", false)),
		"player_customization_overlay_slots": player_customization_overlay_slots,
		"player_customization_overlay_textures": player_customization_overlay_textures,
		"player_socket_glow_perk_level": int(context.get("player_socket_glow_perk_level", 0)),
		"player_perk_visual_part_levels": _get_dict(context.get("player_perk_visual_part_levels", {})),
		"player_socket_debug_overlay_enabled": bool(context.get("player_socket_debug_overlay_enabled", false)),
		"player_mount_rider_lift_px": float(context.get("player_mount_rider_lift_px", 0.0)),
		"player_mount_topdown_active": bool(context.get("player_mount_topdown_active", false)),
		"player_mount_rider_seated": context.get("player_mount_rider_seated", {}) as Dictionary,
		"dash_active": dash_context.get("active", false),
		"dash_timer": float(dash_context.get("timer", 0.0)),
		"dash_elapsed_frames": float(dash_context.get("elapsed_frames", 0.0)),
		"dash_is_half": dash_context.get("is_half", false),
		"dash_direction": dash_context.get("direction", 0.0),
		"dash_recovering": dash_context.get("recovering", false),
		"dash_stun_timer": float(dash_context.get("stun_timer", 0.0)),
		"dash_recovery_total_frames": float(dash_context.get("recovery_total_frames", 0.0)),
		"dash_recovery_progress": float(dash_context.get("recovery_progress", 1.0)),
		"dash_tokens": int(dash_context.get("tokens", 0)),
		"dash_max_tokens": max(1, int(dash_context.get("max_tokens", 1))),
		"dash_charge_timer": float(dash_context.get("charge_timer", 0.0)),
		"dash_recharge_frames": max(1.0, float(dash_context.get("recharge_frames", 300.0))),
		"pillar_drawer": deps.get("pillar_drawer", null),
		"player_pos": player_draw_pos,
		"ghost_possession_paddle_hidden": ghost_possession_paddle_hidden,
		"ghost_possession_player_override": ghost_possession_player_override,
		"player_speed": player_speed,
		"player_walk_direction": player_walk_direction,
		"player_anim_clock": animation_context.get("player_anim_clock", 0.0),
		"player_paddle_size": player_draw_size,
		"player_paddle_scale": float(context.get("player_paddle_scale", 1.0)),
		"player_energy_ratio": player_energy_ratio,
		"player_hit_active": animation_context.get("player_hit_active", false),
		"player_hit_timer": animation_context.get("player_hit_timer", 0.0),
		"player_hit_side": animation_context.get("player_hit_side", -1),
		"player_hit_center": animation_context.get("player_hit_center", false),
		"player_hit_frame": animation_context.get("player_hit_frame", 0),
		"player_hit_frame_count": player_directional_attack_frame_count if has_player_directional_attack_sheet else (8 if has_player_legacy_attack_sheet else (8 if has_commando_attack_sheet else 4)),
		"player_directional_attack_grid_cols": 4,
		"player_directional_attack_grid_rows": player_directional_attack_grid_rows,
		"player_directional_attack_cell_width": 160.0,
		"player_directional_attack_cell_height": 160.0,
		"player_directional_attack_draw_size": player_runtime_draw_size,
		"player_hit_anim_duration": player_base_hit_duration,
		"player_hit_effective_anim_duration": player_effective_hit_duration,
		"player_idle_frame": animation_context.get("player_idle_frame", 0),
		"player_idle_frame_count": (BattleDrawActorCommandoContext.IDLE_FRAME_COUNT if is_commando else PLAYER_IDLE_FRAME_COUNT) if has_player_idle_sheet else 8,
		"player_idle_grid_cols": (BattleDrawActorCommandoContext.IDLE_GRID_COLS if is_commando else PLAYER_IDLE_GRID_COLS) if has_player_idle_sheet else 1,
		"player_idle_grid_rows": (BattleDrawActorCommandoContext.IDLE_GRID_ROWS if is_commando else PLAYER_IDLE_GRID_ROWS) if has_player_idle_sheet else 1,
		"player_idle_cell_width": 160.0 if has_player_idle_sheet else 250.0,
		"player_idle_cell_height": 160.0 if has_player_idle_sheet else 120.0,
		"player_idle_draw_size": player_runtime_draw_size,
		"player_victory_active": bool(boss_result_context.get("player_victory_active", false)) and has_player_victory_sheet,
		"player_victory_frame": clamp(
			int(boss_result_context.get(_player_victory_frame_key, 0)),
			0,
			max(0, _player_victory_frame_count - 1)
		),
		"player_victory_sheet": player_victory_sheet,
		"player_victory_cell_width": 160.0,
		"player_victory_cell_height": 160.0,
		"player_victory_frame_count": _player_victory_frame_count,
		"player_victory_grid_cols": _player_victory_grid_cols,
		"player_victory_draw_size": player_runtime_draw_size,
		"player_void_phantom_charge_active": bool(smasher_void_phantom_context.get("player_void_phantom_charge_active", false)) and has_player_void_phantom_charge_sheet,
		"player_void_phantom_charge_ratio": float(smasher_void_phantom_context.get("player_void_phantom_charge_ratio", 0.0)),
		"player_void_phantom_charge_frame": int(smasher_void_phantom_context.get("player_void_phantom_charge_frame", 0)),
		"player_void_phantom_charge_sheet": player_void_phantom_charge_sheet,
		"player_void_phantom_charge_cell_width": 160.0,
		"player_void_phantom_charge_cell_height": 160.0,
		"player_void_phantom_charge_frame_count": 16,
		"player_void_phantom_charge_grid_cols": 4,
		"player_wheel_spin_active": bool(smasher_wheel_context.get("player_wheel_spin_active", false)) and has_player_wheel_spin_sheet,
		"player_wheel_spin_frame": int(smasher_wheel_context.get("player_wheel_spin_frame", 0)),
		"player_wheel_spin_sheet": player_wheel_spin_sheet,
		"player_wheel_spin_cell_width": float(smasher_wheel_context.get("player_wheel_spin_cell_width", 160.0)),
		"player_wheel_spin_cell_height": float(smasher_wheel_context.get("player_wheel_spin_cell_height", 160.0)),
		"player_wheel_spin_frame_count": int(smasher_wheel_context.get("player_wheel_spin_frame_count", 16)),
		"player_wheel_spin_grid_cols": int(smasher_wheel_context.get("player_wheel_spin_grid_cols", 4)),
		"player_wheel_spin_draw_size": smasher_wheel_context.get("player_wheel_spin_draw_size", Vector2(160.0, 160.0)),
		"player_defeat_active": bool(boss_result_context.get("player_defeat_active", false)) and has_player_defeat_sheet,
		"player_defeat_frame": clamp(
			int(boss_result_context.get(_player_defeat_frame_key, 0)),
			0,
			max(0, _player_defeat_frame_count - 1)
		),
		"player_defeat_sheet": player_defeat_sheet,
		"player_defeat_cell_width": 160.0,
		"player_defeat_cell_height": 160.0,
		"player_defeat_frame_count": _player_defeat_frame_count,
		"player_defeat_grid_cols": _player_defeat_grid_cols,
		"player_defeat_draw_size": player_runtime_draw_size if is_blacksmith else Vector2(160.0, 160.0),
		"player_sprite_frame": animation_context.get("player_sprite_frame", 0),
		"player_directional_walk_cell_width": 160.0,
		"player_directional_walk_cell_height": 160.0,
		"player_directional_walk_frame_count": PLAYER_DIRECTIONAL_WALK_FRAME_COUNT if has_player_directional_walk_sheet else 8,
		"player_directional_walk_grid_cols": PLAYER_DIRECTIONAL_WALK_GRID_COLS if has_player_directional_walk_sheet else 4,
		"player_directional_walk_draw_size": player_runtime_draw_size,
		"has_player_directional_dash_sheet": has_player_directional_dash_sheet,
		"player_directional_dash_cell_width": 160.0,
		"player_directional_dash_cell_height": 160.0,
		"player_directional_dash_frame_count": PLAYER_DIRECTIONAL_DASH_FRAME_COUNT if has_player_directional_dash_sheet else 8,
		"player_directional_dash_grid_cols": PLAYER_DIRECTIONAL_DASH_GRID_COLS if has_player_directional_dash_sheet else 4,
		"player_directional_dash_draw_size": player_runtime_draw_size,
		# Smasher contact-animation state ported from pingfighter.py
		# (`smasher_swing_intensity`, `smasher_shield_raise_timer`,
		# `smasher_left_raise_timer`). Renderers can read intensity to scale
		# lunge / squash, and the bell-strength fields drive procedural
		# shield / left-arm raise overlays during the follow-through window.
		"player_swing_intensity": animation_context.get("player_swing_intensity", 1.0),
		"player_hit_pose_timer": animation_context.get("player_hit_pose_timer", 0.0),
		"player_shield_raise_timer": animation_context.get("player_shield_raise_timer", 0.0),
		"player_left_raise_timer": animation_context.get("player_left_raise_timer", 0.0),
		"player_shield_raise_strength": animation_context.get("player_shield_raise_strength", 0.0),
		"player_left_raise_strength": animation_context.get("player_left_raise_strength", 0.0),
		"player_hit_pose_strength": animation_context.get("player_hit_pose_strength", 0.0),
		"player_color": player_render_context.get("player_color", Color(0.25, 0.45, 1.0)),
		"player_color_light": player_render_context.get("player_color_light", Color(0.40, 0.60, 1.0)),
		"player_sprite_texture": player_sprite_texture,
		"player_walk_left_texture": player_walk_left_texture,
		"player_walk_right_texture": player_walk_right_texture,
		"player_dash_left_texture": player_dash_left_texture,
		"player_dash_right_texture": player_dash_right_texture,
		"player_dash_recover_left_texture": player_dash_recover_left_texture,
		"player_dash_recover_right_texture": player_dash_recover_right_texture,
		"has_player_dash_recover_sheet": player_dash_recover_left_texture is Texture2D or player_dash_recover_right_texture is Texture2D,
		"player_idle_sprite_texture": player_idle_sprite_texture,
		"player_hit_sprite_texture": player_hit_sprite_texture,
		"player_hit_left_strip_texture": player_hit_left_strip_texture,
		"player_hit_right_strip_texture": player_hit_right_strip_texture,
		"player_attack_left_sheet": player_attack_left_sheet,
		"player_attack_right_sheet": player_attack_right_sheet,
		"viper_slash_left_sheet": viper_slash_left_sheet,
		"viper_slash_right_sheet": viper_slash_right_sheet,
		"has_viper_slash_sheet": has_viper_slash_sheet,
		"player_attack_sheet": player_attack_sheet,
		"blacksmith_thor_shield_deploy_sheet": blacksmith_thor_shield_deploy_sheet,
		"has_blacksmith_thor_shield_deploy_sheet": has_blacksmith_thor_shield_deploy_sheet,
		"blacksmith_thor_shield_stretch_texture": blacksmith_thor_shield_stretch_texture,
		"has_blacksmith_thor_shield_stretch_texture": has_blacksmith_thor_shield_stretch_texture,
		"blacksmith_stun_sheet": blacksmith_stun_sheet,
		"has_blacksmith_stun_sheet": has_blacksmith_stun_sheet,
		"blacksmith_stun_frame_count": 8,
		"blacksmith_stun_grid_cols": 4,
		"blacksmith_stun_cell_width": 160.0,
		"blacksmith_stun_cell_height": 160.0,
		"blacksmith_guard_walk_left_sheet": blacksmith_guard_walk_left_sheet,
		"blacksmith_guard_walk_right_sheet": blacksmith_guard_walk_right_sheet,
		"blacksmith_guard_walk_ready": blacksmith_guard_walk_ready,
		"blacksmith_guard_walk_frame_count": 8,
		"blacksmith_guard_walk_grid_cols": 4,
		"blacksmith_guard_walk_cell_width": 160.0,
		"blacksmith_guard_walk_cell_height": 160.0,
		"blacksmith_thor_shield_deploy_active": blacksmith_thor_shield_deploy_active,
		"blacksmith_thor_shield_deploy_frame": blacksmith_thor_shield_deploy_frame,
		"blacksmith_thor_shield_deploy_frame_count": BLACKSMITH_THOR_SHIELD_DEPLOY_FRAME_COUNT,
		"blacksmith_thor_shield_deploy_grid_cols": 4,
		"blacksmith_thor_shield_deploy_grid_rows": 4,
		"blacksmith_thor_shield_deploy_cell_width": 160.0,
		"blacksmith_thor_shield_deploy_cell_height": 160.0,
		"blacksmith_thor_shield_deploy_draw_size": player_runtime_draw_size,
		"blacksmith_umbrella_open_ratio": blacksmith_thor_shield_open_ratio,
		"blacksmith_thor_shield_open_ratio": blacksmith_thor_shield_open_ratio,
		"blacksmith_umbrella_visual_state": str(context.get("blacksmith_umbrella_visual_state", "closed")),
		"viper_wall_cling_left_sheet": viper_wall_cling_left_sheet,
		"viper_wall_cling_right_sheet": viper_wall_cling_right_sheet,
		"has_viper_wall_cling_sheet": has_viper_wall_cling_sheet,
		"viper_wall_cling_frame_count": 8,
		"viper_wall_cling_grid_cols": 4,
		"viper_wall_cling_cell_width": 160.0,
		"viper_wall_cling_cell_height": 160.0,
		"viper_wall_flight_left_sheet": viper_wall_flight_left_sheet,
		"viper_wall_flight_right_sheet": viper_wall_flight_right_sheet,
		"has_viper_wall_flight_sheet": has_viper_wall_flight_sheet,
		"viper_wall_flight_frame_count": 8,
		"viper_wall_flight_grid_cols": 4,
		"viper_wall_flight_cell_width": 160.0,
		"viper_wall_flight_cell_height": 160.0,
		"viper_flying_kick_left_sheet": viper_flying_kick_left_sheet,
		"viper_flying_kick_right_sheet": viper_flying_kick_right_sheet,
		"has_viper_flying_kick_sheet": has_viper_flying_kick_sheet,
		"viper_flying_kick_frame_count": 8,
		"viper_flying_kick_grid_cols": 4,
		"viper_flying_kick_cell_width": 160.0,
		"viper_flying_kick_cell_height": 160.0,
		"viper_tumble_sheet": viper_tumble_sheet,
		"has_viper_tumble_sheet": has_viper_tumble_sheet,
		"viper_tumble_frame_count": 8,
		"viper_tumble_grid_cols": 4,
		"viper_tumble_cell_width": 160.0,
		"viper_tumble_cell_height": 160.0,
		"viper_blade_fire_sheet": viper_blade_fire_sheet,
		"has_viper_blade_fire_sheet": has_viper_blade_fire_sheet,
		"viper_blade_fire_frame_count": 8,
		"viper_blade_fire_grid_cols": 4,
		"viper_blade_fire_cell_width": 160.0,
		"viper_blade_fire_cell_height": 160.0,
		"viper_throw_sheet": viper_throw_sheet,
		"has_viper_throw_sheet": has_viper_throw_sheet,
		"viper_throw_frame_count": 8,
		"viper_throw_grid_cols": 4,
		"viper_throw_cell_width": 160.0,
		"viper_throw_cell_height": 160.0,
		"viper_hover_left_sheet": viper_hover_left_sheet,
		"viper_hover_right_sheet": viper_hover_right_sheet,
		"has_viper_hover_sheet": has_viper_hover_sheet,
		"viper_up_kick_left_sheet": viper_up_kick_left_sheet,
		"viper_up_kick_right_sheet": viper_up_kick_right_sheet,
		"has_viper_up_kick_sheet": has_viper_up_kick_sheet,
		"viper_up_kick_frame_count": 8,
		"viper_up_kick_grid_cols": 4,
		"viper_up_kick_cell_width": 160.0,
		"viper_up_kick_cell_height": 160.0,
		"viper_hover_frame_count": 8,
		"viper_hover_grid_cols": 4,
		"viper_hover_cell_width": 160.0,
		"viper_hover_cell_height": 160.0,
		"viper_stun_sheet": viper_stun_sheet,
		"has_viper_stun_sheet": has_viper_stun_sheet,
		"viper_stun_frame_count": 8,
		"viper_stun_grid_cols": 4,
		"viper_stun_cell_width": 160.0,
		"viper_stun_cell_height": 160.0,
		"viper_confusion_sheet": viper_confusion_sheet,
		"has_viper_confusion_sheet": has_viper_confusion_sheet,
		"viper_confusion_frame_count": 8,
		"viper_confusion_grid_cols": 4,
		"viper_confusion_cell_width": 160.0,
		"viper_confusion_cell_height": 160.0,
		"viper_venom_edge_strike_sheet": viper_venom_edge_strike_sheet,
		"has_viper_venom_edge_strike_sheet": has_viper_venom_edge_strike_sheet,
		"viper_venom_edge_strike_frame_count": 8,
		"viper_venom_edge_strike_grid_cols": 4,
		"viper_venom_edge_strike_cell_width": 160.0,
		"viper_venom_edge_strike_cell_height": 160.0,
		"commando_weapon_fire_sheet": commando_weapon_fire_sheet if commando_weapon_fire_active else null,
		"commando_weapon_fire_active": commando_weapon_fire_active,
		"commando_weapon_fire_id": commando_weapon_fire_id if commando_weapon_fire_active else "",
		"commando_weapon_fire_frame": commando_weapon_fire_frame,
		"commando_weapon_fire_flip_h": commando_context.get_weapon_fire_flip_h(
			commando_weapon_fire_active,
			commando_weapon_fire_id,
			player_walk_direction,
			player_draw_pos,
			player_draw_size,
			commando_firearm_context
		),
		"commando_weapon_fire_grid_cols": 4,
		"commando_weapon_fire_grid_rows": 2,
		"commando_weapon_fire_frame_count": 8,
		"commando_ak47_fire_active": commando_weapon_fire_active and commando_weapon_fire_id == "ak47",
		"commando_bazooka_fire_active": commando_weapon_fire_active and commando_weapon_fire_id == "bazooka",
		"commando_net_gun_fire_active": commando_weapon_fire_active and commando_weapon_fire_id == "net_gun",
		"commando_bowling_trap_place_active": commando_weapon_fire_active and commando_weapon_fire_id == "bowling_trap",
		"commando_suicide_drone_control_active": commando_weapon_fire_active and commando_weapon_fire_id == "suicide_drone",
		"commando_pistol_fire_sheet": commando_pistol_fire_sheet,
		"commando_pistol_fire_active": commando_pistol_fire_active,
		"commando_pistol_fire_frame": commando_pistol_fire_frame,
		"commando_pistol_fire_flip_h": commando_pistol_fire_active and player_walk_direction < 0,
		"commando_pistol_fire_grid_cols": 4,
		"commando_pistol_fire_grid_rows": 2,
		"commando_pistol_fire_frame_count": 8,
		"commando_radio_call_sheet": commando_radio_call_sheet,
		"commando_radio_call_active": commando_radio_call_active,
		"commando_radio_call_source_active": commando_radio_call_source_active,
		"commando_radio_call_frame": commando_radio_call_frame,
		"commando_radio_call_grid_cols": BattleDrawActorCommandoContext.RADIO_CALL_GRID_COLS,
		"commando_radio_call_grid_rows": BattleDrawActorCommandoContext.RADIO_CALL_GRID_ROWS,
		"commando_radio_call_frame_count": BattleDrawActorCommandoContext.RADIO_CALL_FRAME_COUNT,
		"commando_radio_call_cell_width": 160.0,
		"commando_radio_call_cell_height": 160.0,
		"commando_attack_sheet": commando_attack_sheet,
		"commando_attack_active": commando_attack_active,
		"commando_attack_flip_h": commando_attack_active and int(animation_context.get("player_hit_side", -1)) < 0,
		"commando_attack_grid_cols": 4,
		"commando_attack_grid_rows": 2,
		"commando_attack_frame_count": 8,
		"commando_attack_cell_width": 160.0,
		"commando_attack_cell_height": 160.0,
		"player_commando_attack_draw_size": Vector2(160.0, 160.0),
		# Commando weapon overlay system (Phase 3 of per-firearm visual swap).
		# When `commando_current_weapon_id` is anything other than "pistol", the
		# matching overlay sprite is drawn on top of the base character sheet at
		# a per-direction anchor so the rifle / launcher / trap / drone visually
		# replaces the pistol that is baked into the idle/walk_* sheets. Pistol
		# is the default visual and needs no overlay.
		# Anchors are authored in 160x160 reference-cell coordinates. The
		# renderer scales them to the actual `player_visual_rect` size.
		"commando_current_weapon_id": commando_current_weapon_id if is_commando else "pistol",
		"commando_weapon_b2_animation_state": commando_b2_animation_state,
		"commando_weapon_b2_frame_index": commando_b2_frame_index,
		"commando_weapon_b2_frame_anchor": commando_b2_frame_anchor,
		"commando_weapon_b2_weapon_pivot": commando_b2_weapon_pivot,
		"commando_weapon_b2_texture": commando_b2_texture if commando_b2_renderable else null,
		"commando_weapon_b2_anchor": commando_b2_anchor,
		"commando_weapon_b2_frame_rot": float(commando_b2_frame_anchor.get("rot", 0.0)),
		"commando_weapon_b2_draw_size": commando_b2_weapon_pivot.get("draw_size", Vector2.ZERO),
		"commando_weapon_b2_pivot_primary": commando_b2_weapon_pivot.get("pivot_primary", Vector2.ZERO),
		"commando_weapon_b2_base_rot": float(commando_b2_weapon_pivot.get("base_rot", 0.0)),
		"commando_weapon_b2_flip_h": commando_b2_flip_h,
		"commando_weapon_b2_renderable": commando_b2_renderable,
		"commando_weapon_overlay_texture": _get_value(textures, commando_context.get_overlay_texture_key(commando_current_weapon_id)) if is_commando else null,
		"commando_weapon_overlay_anchor_back": commando_context.get_overlay_anchor_back(commando_current_weapon_id),
		"commando_weapon_overlay_anchor_left": commando_context.get_overlay_anchor_left(commando_current_weapon_id),
		"commando_weapon_overlay_anchor_right": commando_context.get_overlay_anchor_right(commando_current_weapon_id),
		"commando_weapon_overlay_draw_size": commando_context.get_overlay_draw_size(commando_current_weapon_id),
		"commando_weapon_overlay_flip_h_for_walk_left": commando_context.get_overlay_flip_h_for_walk_left(commando_current_weapon_id),
		# Pistol-fire dest rect: 160x160 matches the standardized v4 sheet
		# (640x320 / cell 160x160) — same dest size as idle/walk for unified
		# scale. Body lands at ~99-100px, matching idle exactly. Previous
		# 80x107 was needed for the legacy v3 sheet (1264x848 / cell 316x424)
		# that has been replaced with the standardized v4 layout.
		"player_commando_weapon_fire_draw_size": Vector2(160.0, 160.0),
		"player_pistol_fire_draw_size": Vector2(160.0, 160.0),
		"player_commando_radio_call_draw_size": Vector2(160.0, 160.0),
		"stage1_center_background_texture": _get_value(textures, "stage1_center_background_texture"),
		"stage1_center_border_texture": _get_value(textures, "stage1_center_border_texture"),
		"boss_pos": boss_draw_pos,
		"boss_paddle_size": _get_vector2(context, "boss_paddle_size", Vector2.ZERO),
		"boss_hitbox_height": float(context.get("boss_hitbox_height", 0.0)),
		"boss_color": boss_fallback_color,
		"boss_color_light": boss_fallback_color_light,
		"boss_sprite_draw_size": boss_sprite_draw_size,
		"boss_visual_center_y_offset": boss_visual_center_y_offset,
		"boss_max_health": max(0, int(context.get("boss_max_health", 0))),
		"boss_current_health": clamp(int(context.get("boss_current_health", 0)), 0, max(0, int(context.get("boss_max_health", 0)))),
		"boss_health_damage_units": max(0, int(context.get("boss_health_damage_units", 0))),
		"boss_health_visible": max(0, int(context.get("boss_max_health", 0))) > 0,
		"boss_health_ratio": _get_boss_health_ratio(context),
		"boss_last_damage_source": str(context.get("boss_last_damage_source", "")),
		"boss_defeated_by_health": bool(context.get("boss_defeated_by_health", false)),
		"boss_sprite_frame": animation_context.get("boss_sprite_frame", 0),
		"boss_walk_frame_count": BOSS_WALK_FRAME_COUNT,
		"boss_walk_grid_cols": BOSS_WALK_GRID_COLS,
		"boss_facing": animation_context.get("boss_facing", 1),
		"boss_is_walking": animation_context.get("boss_is_walking", false),
		"boss_idle_frame": animation_context.get("boss_idle_frame", 0),
		"boss_hit_active": animation_context.get("boss_hit_active", false),
		"boss_hit_frame": animation_context.get("boss_hit_frame", 0),
		"boss_hit_facing": animation_context.get("boss_hit_facing", 1),
		"boss_hit_flash_active": animation_context.get("boss_hit_flash_active", false),
		"boss_hit_flash_strength": animation_context.get("boss_hit_flash_strength", 0.0),
		"boss_hit_flash_tier": animation_context.get("boss_hit_flash_tier", -1),
		"boss_walk_left_sheet": _get_value(textures, "boss_walk_left_sheet"),
		"boss_walk_right_sheet": _get_value(textures, "boss_walk_right_sheet"),
		"boss_idle_sheet": _get_value(textures, "boss_idle_sheet"),
		"boss_attack_sheet": _get_value(textures, "boss_attack_sheet"),
		"boss_quake_stomp_sheet": _get_value(textures, "boss_quake_stomp_sheet"),
		"boss_dash_sheet": _get_value(textures, "boss_dash_sheet"),
		"boss_turn_sheet": _get_value(textures, "boss_turn_sheet"),
		"boss_victory_sheet": _get_value(textures, "boss_victory_sheet"),
		"boss_defeat_sheet": _get_value(textures, "boss_defeat_sheet"),
		"boss_stun_sheet": _get_value(textures, "boss_stun_sheet"),
		"boss_whip_sheet": _get_value(textures, "boss_whip_sheet"),
		"boss_paengi_top_whip_sheet": _get_value(textures, "boss_paengi_top_whip_sheet"),
		"boss_fan_throw_sheet": _get_value(textures, "boss_fan_throw_sheet"),
		"boss_fan_projectile_texture": _get_value(textures, "boss_fan_projectile_texture"),
		"boss_fan_wind_sheet": _get_value(textures, "boss_fan_wind_sheet"),
		"stage1_pojol_patrol_walk_sheet": _get_value(textures, "stage1_pojol_patrol_walk_sheet"),
		"boss_sprite_sheet": _get_value(textures, "boss_sprite_sheet"),
		"boss_hit_sprite_sheet": _get_value(textures, "boss_hit_sprite_sheet"),
	}
	_perf_end(perf_logger, "context.actor.compose", actor_sample_start)

	actor_sample_start = _perf_begin(perf_logger)
	actor_context.merge(boss_result_context, true)
	actor_context["player_victory_frame"] = clamp(
		int(boss_result_context.get(_player_victory_frame_key, 0)),
		0,
		max(0, _player_victory_frame_count - 1)
	)
	actor_context["player_defeat_frame"] = clamp(
		int(boss_result_context.get(_player_defeat_frame_key, 0)),
		0,
		max(0, _player_defeat_frame_count - 1)
	)
	actor_context.merge(revival_result_context, true)
	# 승리 전리품 페이즈의 보스 defeat 키(boss_defeat_active / boss_result_frame /
	# boss_defeat_frame)도 렌더러-대면 컨텍스트에 실어야 한다 — combined(텍스처
	# sync용)에만 merge하면 보스가 슬럼프 없이 일반 포즈로 남는다.
	actor_context.merge(victory_loot_result_context, true)
	actor_context.merge(boss_dash_context, true)
	if commando_aim_sheets_loaded:
		actor_context.merge(commando_context.build_aim_context(
			textures,
			deps,
			animation_context,
			player_speed,
			player_walk_direction,
			commando_current_weapon_id,
			commando_firearm_context
		), true)
	stage_context.merge_into(actor_context)
	actor_context.merge(active_item_context, true)
	actor_context.merge(mythic_item_context, true)
	actor_context.merge(status_effect_context, true)
	# 벼리 스턴 시트(byeori_stun_v2)는 토르 실드를 펼치지 않았고 승패 화면이 아닐 때만 렌더러가
	# 고른다. 시트 속 별은 게임 크기에서 점처럼 작아서 공용 스턴 별 오버레이는 다른 캐릭터처럼 그대로 둔다.
	var blacksmith_stun_sheet_active: bool = (
		has_blacksmith_stun_sheet
		and bool(actor_context.get("status_player_stun_active", false))
		and not blacksmith_thor_shield_deploy_active
		and not bool(actor_context.get("player_victory_active", false))
		and not bool(actor_context.get("player_defeat_active", false))
	)
	actor_context["blacksmith_stun_sheet_active"] = blacksmith_stun_sheet_active
	# 벼리 화차 망치질(2026-10-06): 토르 실드·스턴·승패 화면이 아닐 때 공격 시트로 청사진을 내려친다.
	actor_context["blacksmith_turret_hammer_active"] = (
		is_blacksmith
		and bool(context.get("blacksmith_turret_hammer_active", false))
		and not blacksmith_thor_shield_deploy_active
		and not blacksmith_stun_sheet_active
		and not bool(actor_context.get("player_victory_active", false))
		and not bool(actor_context.get("player_defeat_active", false))
	)
	actor_context["blacksmith_turret_hammer_frame"] = int(context.get("blacksmith_turret_hammer_frame", 0))
	actor_context["blacksmith_turret_hammer_side"] = int(context.get("blacksmith_turret_hammer_side", 1))
	actor_context.merge(warp_gate_context, true)
	var nimbus_state: Object = deps.get("smasher_nimbus_ride_state", null)
	if is_smasher and nimbus_state != null:
		var nimbus_context: Dictionary = nimbus_state.get_actor_draw_context()
		actor_context["nimbus_ride"] = nimbus_context
		if nimbus_state.is_airborne():
			actor_context["warp_gate_afterimage_samples"] = nimbus_context.get("trail_samples", [])
			actor_context["viper_jetpack_floor_y"] = float(context.get("player_floor_y", 750.0 - player_draw_size.y))
			actor_context["viper_jetpack_altitude_ratio"] = clampf(float(nimbus_context.get("offset_y", 0.0)) / 350.0, 0.0, 1.0)
	if is_commando:
		actor_context.merge(commando_firearm_context, true)
	if is_viper:
		actor_context.merge(viper_jetpack_context, true)
		actor_context.merge(viper_skill_context, true)
	# 지굴왕 비전 땅굴파기는 공용 비전초식이라 모든 캐릭터에 그림 계약을 싣는다.
	var molewang_vision_state = deps.get("molewang_vision_chosik_state", null)
	if molewang_vision_state != null and molewang_vision_state.has_method("get_actor_draw_context"):
		var tunnel_draw_context: Dictionary = molewang_vision_state.get_actor_draw_context()
		if not tunnel_draw_context.is_empty():
			actor_context.merge(tunnel_draw_context, true)
	if is_smasher:
		# 캐릭터 옆 세로 콤보 바 입력. 상태가 평면 키를 제자리 기록한다.
		var smasher_combo_state = deps.get("smasher_combo_state", null)
		if smasher_combo_state != null and smasher_combo_state.has_method("write_side_gauge_draw_context"):
			smasher_combo_state.write_side_gauge_draw_context(actor_context)
	if _is_stage2_speed_defense_status_immune(actor_context):
		_suppress_boss_disable_draw_context(actor_context)
	actor_context.merge(_get_paddle_hologram_context(deps), true)
	SanjeokCombatArt.apply(actor_context, textures, str(context.get("event_encounter_id", "")), boss_paddle_shrink_scale)
	SanjeokMapArt.apply(actor_context, textures, str(context.get("event_encounter_id", "")))
	MonkeyCombatArt.apply(actor_context, textures, str(context.get("event_encounter_id", "")))
	_perf_end(perf_logger, "context.actor.merge", actor_sample_start)
	return actor_context


func _get_blacksmith_thor_shield_open_ratio(context: Dictionary) -> float:
	if context.has("blacksmith_umbrella_open_ratio"):
		return clamp(float(context.get("blacksmith_umbrella_open_ratio", 0.0)), 0.0, 1.0)
	if context.has("blacksmith_thor_shield_open_ratio"):
		return clamp(float(context.get("blacksmith_thor_shield_open_ratio", 0.0)), 0.0, 1.0)
	var anim_timer: float = max(0.0, float(context.get("blacksmith_umbrella_anim_timer", 0.0)))
	if bool(context.get("blacksmith_umbrella_retracting", false)):
		return clamp(anim_timer / BLACKSMITH_THOR_SHIELD_ANIM_SECONDS, 0.0, 1.0)
	if bool(context.get("blacksmith_umbrella_open", false)):
		if anim_timer <= 0.0:
			return 1.0
		return clamp(1.0 - anim_timer / BLACKSMITH_THOR_SHIELD_ANIM_SECONDS, 0.0, 1.0)
	return 0.0


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


# Mirror of Python's `get_paddle_hologram_state()` from pingfighter.py §122551:
# during the ball spawn intro the player and boss paddles are first hidden,
# then materialize with a glitch reveal in the last `PADDLE_HOLOGRAM_DURATION`
# of the intro. Stage 1 actor renderers consult these keys to gate visibility
# and apply the materialize effect; outside the intro the keys default to
# "fully visible" and the renderers run unchanged.
func _get_paddle_hologram_context(deps: Dictionary) -> Dictionary:
	var ball_spawn_intro: Object = deps.get("stage_ball_spawn_intro", null)
	if ball_spawn_intro == null or not ball_spawn_intro.has_method("get_paddle_hologram_state"):
		return {
			"paddle_hologram_should_draw": true,
			"paddle_hologram_progress": 1.0,
			"paddle_hologram_active": false,
		}
	var state: Dictionary = ball_spawn_intro.get_paddle_hologram_state()
	return {
		"paddle_hologram_should_draw": bool(state.get("should_draw", true)),
		"paddle_hologram_progress": float(state.get("progress", 1.0)),
		"paddle_hologram_active": bool(state.get("active", false)),
	}


func _should_read_actor_draw_context(source: Object) -> bool:
	if source == null or not source.has_method("get_actor_draw_context"):
		return false
	if source.has_method("has_actor_draw_context"):
		return bool(source.has_actor_draw_context())
	return true


func _get_value(source: Dictionary, key: String) -> Variant:
	return source.get(key, null)


func _get_dict(value: Variant) -> Dictionary:
	return BattleContextReader.get_dictionary(value)


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _is_stage2_speed_defense_status_immune(context: Dictionary) -> bool:
	if int(context.get("current_stage", 0)) != 2:
		return false
	return (
		bool(context.get("stage2_speed_defense_status_immunity_active", false))
		or bool(context.get("stage2_speed_defense_active", false))
	)


func _is_gaksital_variant(context: Dictionary) -> bool:
	var variant: String = str(context.get("stage1_boss_variant", "dalji")).strip_edges().to_lower()
	return variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]


func _is_pododaejang_variant(context: Dictionary) -> bool:
	return _normalize_stage1_boss_variant(context.get("stage1_boss_variant", "dalji")) == "podo"


func _normalize_stage1_boss_variant(value: Variant) -> String:
	var variant: String = str(value).strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	return "dalji"


func _suppress_boss_disable_draw_context(context: Dictionary) -> void:
	for key in [
		"active_item_boss_stun_active",
		"active_item_boss_stun_frame",
		"active_item_boss_stun_stars_suppressed",
		"boss_electric_stun_active",
		"active_item_boss_confusion_active",
		"ragnarok_hammer_boss_stun_active",
		"ragnarok_hammer_electric_stun_active",
		"ragnarok_hammer_boss_knockback_active",
	]:
		context.erase(key)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BattleContextReader.get_vector2(source, key, fallback)


func _get_render_boss_pos(context: Dictionary, fallback: Vector2) -> Vector2:
	if not bool(context.get("boss_render_interpolation_enabled", true)):
		return fallback
	var previous: Vector2 = _get_vector2(context, "boss_pos_prev", fallback)
	var fraction: float = _get_manual_interpolation_fraction(context, "boss_interp_last_physics_usec")
	return previous.lerp(fallback, fraction)


func _get_manual_interpolation_fraction(context: Dictionary, key: String) -> float:
	var last_physics_usec: int = int(context.get(key, 0))
	if last_physics_usec <= 0:
		return clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var tick_rate: float = float(Engine.physics_ticks_per_second)
	var tick_usec: float = 1000000.0 / max(1.0, tick_rate)
	var elapsed_usec: float = float(Time.get_ticks_usec() - last_physics_usec)
	return clampf(elapsed_usec / tick_usec, 0.0, 1.0)


func _get_boss_health_ratio(context: Dictionary) -> float:
	var max_health: int = max(0, int(context.get("boss_max_health", 0)))
	if max_health <= 0:
		return 0.0
	var current_health: int = clamp(int(context.get("boss_current_health", max_health)), 0, max_health)
	return clamp(float(current_health) / float(max_health), 0.0, 1.0)

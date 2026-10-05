extends RefCounted

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BattleSceneUpdatePrewarmKeySets := preload(
	"res://scripts/core/battle_scene_update_prewarm_key_sets.gd"
)
const PlayerCharacterRuntime := preload(
	"res://scripts/characters/player_character_runtime.gd"
)

var character_runtime: Object = PlayerCharacterRuntime.new()


func build_prewarm_key(owner: Object) -> String:
	return "%s:%d" % [
		character_runtime.normalize(_get_owner_value(
			owner,
			"selected_character_type",
			"smasher"
		)),
		int(_get_owner_value(owner, "current_stage", 1)),
	]


func get_player_control_context_keys(character_type: String) -> Array:
	var normalized_character: String = character_runtime.normalize(character_type)
	var keys: Array = [
		"stage3_boss_skill_state",
		"status_effect_state",
		character_runtime.get_input_reader_key(normalized_character),
		"mythic_item_runtime",
		"boss_ai_state",
		"impact_effects",
		character_runtime.get_dash_state_key(normalized_character),
		character_runtime.get_skill_state_key(normalized_character),
		character_runtime.get_skill_config_key(normalized_character),
		# The player-control builder observes the live ball freeze through this
		# legacy-keyed state for every character, not only Smasher.
		"smasher_power_smash_state",
	]
	if character_runtime.is_viper(normalized_character):
		keys.append_array([
			"viper_skill_runtime",
			"viper_jetpack_state",
			# 선풍각 유도(cfb414819)가 발동 프레임 즉시 타격의 감쇠 소유자를 deps 빌더에서
			# get_instance("ball_physics") 로 공급한다. 프리웜 키가 빌더 요청과 1:1 이어야
			# stutter_b_boot_warmup 씰이 지키는 콜드 생성 0 계약이 유지된다(GRT-042).
			"ball_physics",
		])
	elif character_runtime.is_optimus(normalized_character):
		keys.append("optimus_energy_state")
	elif character_runtime.is_commando(normalized_character):
		keys.append_array([
			"commando_weapon_controller",
			"commando_emergency_supply_state",
			"commando_reload_delivery_state",
			"commando_firearm_runtime",
			# 트윈스틱 조준(2026-09-22): 컨트롤 deps 빌더가 매 틱 요청하는 키와 1:1(콜드 생성 0, GRT-003/042).
			"commando_aim_state",
			"commando_supply_drop_state",
		])
	elif character_runtime.is_blacksmith(normalized_character):
		keys.append_array([
			"blacksmith_thor_shield_state",
			"blacksmith_skill_state",
			"blacksmith_skill_config",
			"blacksmith_turret_state",
		])
	else:
		keys.append_array([
			"smasher_drive_input_state",
			"smasher_power_smash_state",
			"smasher_plasma_state",
			"smasher_recovery_state",
			"smasher_cleanse_state",
			"smasher_warp_gate_state",
			"smasher_wheel_state",
			"smasher_overdrive_state",
			"smasher_void_phantom_state",
			"smasher_magnum_grip_state",
			"smasher_dash_spirit_state",
			"smasher_shield_kiting_state",
			"smasher_combo_state",
		])
	keys.append_array([
		"player_movement_state",
		"runtime_perk_state",
		"dalji_vision_chosik_state",
		"gaksital_vision_chosik_state",
		"cheongringwi_vision_chosik_state",
		"yeonmyo_vision_chosik_state",
		"molewang_vision_chosik_state",
		"orb_hud_state",
		"active_item_runtime",
		"round_flow_state",
		# Also constructs its short_hitstop_state before the first input/ball hit.
		"game_audio",
		"battle_feedback_state",
	])
	return _unique_non_empty_keys(keys)


func get_effects_context_keys(owner: Object) -> Array:
	var character_type: String = character_runtime.normalize(_get_owner_value(
		owner,
		"selected_character_type",
		"smasher"
	))
	var current_stage: int = int(_get_owner_value(owner, "current_stage", 1))
	var keys: Array = []
	keys.append_array(BattleSceneUpdatePrewarmKeySets.EFFECTS_CORE_PREWARM_KEYS)
	keys.append_array(
		BattleSceneUpdatePrewarmKeySets.EFFECTS_COMMON_CHARACTER_PREWARM_KEYS
	)
	if character_runtime.is_viper(character_type):
		keys.append_array(BattleSceneUpdatePrewarmKeySets.EFFECTS_VIPER_PREWARM_KEYS)
	elif character_runtime.is_commando(character_type):
		keys.append_array(BattleSceneUpdatePrewarmKeySets.EFFECTS_COMMANDO_PREWARM_KEYS)
	elif character_runtime.is_blacksmith(character_type):
		keys.append_array(["blacksmith_thor_shield_state"])
	elif not character_runtime.is_optimus(character_type):
		keys.append_array(BattleSceneUpdatePrewarmKeySets.EFFECTS_SMASHER_PREWARM_KEYS)
	keys.append_array(get_stage_runtime_keys(current_stage, false))
	return _unique_non_empty_keys(keys)


func get_match_flow_context_keys(owner: Object) -> Array:
	var character_type: String = character_runtime.normalize(_get_owner_value(
		owner,
		"selected_character_type",
		"smasher"
	))
	var current_stage: int = int(_get_owner_value(owner, "current_stage", 1))
	var keys: Array = []
	keys.append_array(BattleSceneUpdatePrewarmKeySets.ROUND_RESTART_PREWARM_KEYS)
	keys.append_array(BattleSceneUpdatePrewarmKeySets.MATCH_STATE_PREWARM_KEYS)
	keys.append_array(BattleSceneUpdatePrewarmKeySets.MATCH_ITEM_RUNTIME_PREWARM_KEYS)
	keys.append_array(_get_match_player_skill_keys(character_type))
	keys.append_array(get_stage_runtime_keys(current_stage, false))
	return _unique_non_empty_keys(keys)


func get_stage_runtime_keys(current_stage: int, include_all_stages: bool) -> Array:
	var keys: Array = []
	keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE_RUNTIME_COMMON_PREWARM_KEYS)
	if include_all_stages:
		keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE1_RUNTIME_PREWARM_KEYS)
		keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE2_RUNTIME_PREWARM_KEYS)
		keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE3_RUNTIME_PREWARM_KEYS)
		keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE4_RUNTIME_PREWARM_KEYS)
		keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE5_RUNTIME_PREWARM_KEYS)
		keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE6_RUNTIME_PREWARM_KEYS)
		return _unique_non_empty_keys(keys)
	match current_stage:
		1:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE1_RUNTIME_PREWARM_KEYS)
		2:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE2_RUNTIME_PREWARM_KEYS)
		3:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE3_RUNTIME_PREWARM_KEYS)
		4:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE4_RUNTIME_PREWARM_KEYS)
		5:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE5_RUNTIME_PREWARM_KEYS)
		6:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE6_RUNTIME_PREWARM_KEYS)
		_:
			keys.append_array(BattleSceneUpdatePrewarmKeySets.STAGE1_RUNTIME_PREWARM_KEYS)
	return _unique_non_empty_keys(keys)


func _get_match_player_skill_keys(character_type: String) -> Array:
	var normalized_character: String = character_runtime.normalize(character_type)
	var keys: Array = []
	keys.append_array(
		BattleSceneUpdatePrewarmKeySets.MATCH_PLAYER_SKILL_COMMON_PREWARM_KEYS
	)
	if character_runtime.is_viper(normalized_character):
		keys.append_array(BattleSceneUpdatePrewarmKeySets.MATCH_VIPER_SKILL_PREWARM_KEYS)
	elif character_runtime.is_commando(normalized_character):
		keys.append_array(BattleSceneUpdatePrewarmKeySets.MATCH_COMMANDO_SKILL_PREWARM_KEYS)
	elif character_runtime.is_optimus(normalized_character):
		keys.append_array(BattleSceneUpdatePrewarmKeySets.MATCH_OPTIMUS_SKILL_PREWARM_KEYS)
	elif character_runtime.is_blacksmith(normalized_character):
		keys.append_array([
			"blacksmith_skill_state",
			"blacksmith_skill_config",
			"blacksmith_thor_shield_state",
			"blacksmith_turret_state",
		])
	else:
		keys.append_array(BattleSceneUpdatePrewarmKeySets.MATCH_SMASHER_SKILL_PREWARM_KEYS)
	return keys


func _unique_non_empty_keys(keys: Array) -> Array:
	var unique_keys: Array = []
	for key_value in keys:
		var key := str(key_value)
		if key.is_empty() or unique_keys.has(key):
			continue
		unique_keys.append(key)
	return unique_keys


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	return BattleSceneOwnerReader.get_value(owner, key, fallback)

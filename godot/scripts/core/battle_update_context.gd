extends RefCounted

const BattleUpdateActorContext := preload("res://scripts/core/battle_update_actor_context.gd")
const BattleUpdateEffectsContext := preload("res://scripts/core/battle_update_effects_context.gd")
const BattleUpdateMatchFlowContext := preload("res://scripts/core/battle_update_match_flow_context.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")

var actor_context: Object = BattleUpdateActorContext.new()
var effects_context: Object = BattleUpdateEffectsContext.new()
var match_flow_context: Object = BattleUpdateMatchFlowContext.new()


func build_player_control_config(character_type: String = PlayerCharacterRuntime.SMASHER, owner: Object = null) -> Dictionary:
	return actor_context.build_player_control_config(character_type, owner)


func build_player_control_deps(registry: Object, character_type: String = PlayerCharacterRuntime.SMASHER) -> Dictionary:
	return actor_context.build_player_control_deps(registry, character_type)


func build_boss_ai_context(owner: Object, registry: Object) -> Dictionary:
	return actor_context.build_boss_ai_context(owner, registry)


func build_effects_context(owner: Object, registry: Object) -> Dictionary:
	return effects_context.build_context(owner, registry)


func build_effects_deps(
	registry: Object,
	current_stage: int = 1,
	character_type: String = "",
	stage1_boss_variant: String = "dalji"
) -> Dictionary:
	return effects_context.build_deps(registry, current_stage, character_type, stage1_boss_variant)


func build_effects_deps_step(
	registry: Object,
	current_stage: int = 1,
	character_type: String = "",
	stage1_boss_variant: String = "dalji"
) -> bool:
	if effects_context.has_method("build_deps_step"):
		return bool(effects_context.build_deps_step(
			registry,
			current_stage,
			character_type,
			stage1_boss_variant
		))
	build_effects_deps(registry, current_stage, character_type, stage1_boss_variant)
	return true


func get_effects_deps_prewarm_debug_label() -> String:
	if effects_context.has_method("get_prewarm_debug_label"):
		return str(effects_context.get_prewarm_debug_label())
	return "finalize"


func build_match_flow_deps(
	registry: Object,
	current_stage: int = 1,
	perf_logger: Object = null,
	perf_label_prefix: String = "",
	include_all_stage_deps: bool = true,
	character_type: String = ""
) -> Dictionary:
	return match_flow_context.build_deps(
		registry,
		current_stage,
		perf_logger,
		perf_label_prefix,
		include_all_stage_deps,
		character_type
	)

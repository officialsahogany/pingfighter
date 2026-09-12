extends RefCounted

const EventCombatIdentity := preload("res://scripts/tower_ascent/tower_event_combat_identity.gd")

const BattleUpdateEffectsCharacterDepsBuilder := preload("res://scripts/core/battle_update_effects_character_deps_builder.gd")
const BattleUpdateEffectsCoreDepsBuilder := preload("res://scripts/core/battle_update_effects_core_deps_builder.gd")
const BattleUpdateStageRuntimeDepsBuilder := preload("res://scripts/core/battle_update_stage_runtime_deps_builder.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")

var character_deps_builder: Object = BattleUpdateEffectsCharacterDepsBuilder.new()
var core_deps_builder: Object = BattleUpdateEffectsCoreDepsBuilder.new()
var stage_runtime_deps_builder: Object = BattleUpdateStageRuntimeDepsBuilder.new()
var _character_runtime: Object = PlayerCharacterRuntime.new()

var _cached_registry: Object = null
var _cached_stage: int = -1
var _cached_character_type := ""
var _cached_stage1_boss_variant := ""
var _cached_deps: Dictionary = {}
var _has_cached_deps: bool = false
var _prewarm_step_index := 0
var _prewarm_deps: Dictionary = {}
var _prewarm_registry: Object = null
var _prewarm_stage := -1
var _prewarm_character_type := ""
var _prewarm_stage1_boss_variant := ""
var _prewarm_debug_label := "prepare"


func build_deps(
	registry: Object,
	current_stage: int = 1,
	character_type: String = "",
	stage1_boss_variant: String = "dalji"
) -> Dictionary:
	var trimmed_character_type: String = character_type.strip_edges()
	var cache_character_type: String = "" if trimmed_character_type == "" else _character_runtime.normalize(trimmed_character_type)
	var normalized_stage1_boss_variant: String = EventCombatIdentity.skill_variant(registry, current_stage, _normalize_stage1_boss_variant(stage1_boss_variant))
	if (
		_has_cached_deps
		and registry == _cached_registry
		and current_stage == _cached_stage
		and cache_character_type == _cached_character_type
		and normalized_stage1_boss_variant == _cached_stage1_boss_variant
	):
		return _cached_deps.duplicate()

	var deps: Dictionary = core_deps_builder.build_deps(registry)
	deps.merge(character_deps_builder.build_deps(registry, character_type), true)
	deps.merge(stage_runtime_deps_builder.build_deps(registry, current_stage, false, normalized_stage1_boss_variant), true)
	_cached_registry = registry
	_cached_stage = current_stage
	_cached_character_type = cache_character_type
	_cached_stage1_boss_variant = normalized_stage1_boss_variant
	_cached_deps = deps
	_has_cached_deps = true
	return _cached_deps.duplicate()


func build_deps_step(
	registry: Object,
	current_stage: int = 1,
	character_type: String = "",
	stage1_boss_variant: String = "dalji"
) -> bool:
	var normalized_character := _normalize_character_cache_key(character_type)
	var normalized_variant := EventCombatIdentity.skill_variant(registry, current_stage, _normalize_stage1_boss_variant(stage1_boss_variant))
	if _matches_cache(registry, current_stage, normalized_character, normalized_variant):
		_prewarm_debug_label = "done"
		return true
	if (
		_prewarm_registry != registry
		or _prewarm_stage != current_stage
		or _prewarm_character_type != normalized_character
		or _prewarm_stage1_boss_variant != normalized_variant
	):
		_prewarm_step_index = 0
		_prewarm_deps.clear()
		_prewarm_registry = registry
		_prewarm_stage = current_stage
		_prewarm_character_type = normalized_character
		_prewarm_stage1_boss_variant = normalized_variant
	match _prewarm_step_index:
		0:
			_prewarm_debug_label = "prepare"
			_prewarm_deps.clear()
		1:
			_prewarm_debug_label = "core"
			_prewarm_deps = core_deps_builder.build_deps(registry)
		2:
			_prewarm_debug_label = "character"
			_prewarm_deps.merge(character_deps_builder.build_deps(registry, character_type), true)
		3:
			_prewarm_debug_label = "stage"
			_prewarm_deps.merge(
				stage_runtime_deps_builder.build_deps(
					registry,
					current_stage,
					false,
					normalized_variant
				),
				true
			)
		4:
			_prewarm_debug_label = "commit"
			_cached_registry = registry
			_cached_stage = current_stage
			_cached_character_type = normalized_character
			_cached_stage1_boss_variant = normalized_variant
			_cached_deps = _prewarm_deps
			_has_cached_deps = true
			_prewarm_deps = {}
			_prewarm_step_index = 0
			_prewarm_debug_label = "done"
			return true
	_prewarm_step_index += 1
	return false


func get_prewarm_debug_label() -> String:
	return _prewarm_debug_label


func _matches_cache(
	registry: Object,
	current_stage: int,
	character_type: String,
	stage1_boss_variant: String
) -> bool:
	return (
		_has_cached_deps
		and registry == _cached_registry
		and current_stage == _cached_stage
		and character_type == _cached_character_type
		and stage1_boss_variant == _cached_stage1_boss_variant
	)


func _normalize_character_cache_key(character_type: String) -> String:
	var trimmed := character_type.strip_edges()
	return "" if trimmed == "" else _character_runtime.normalize(trimmed)


func _normalize_stage1_boss_variant(value: Variant) -> String:
	var variant: String = str(value).strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	return "dalji"
